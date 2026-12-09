
import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:provider/provider.dart';

import 'Usuario_Service.dart';
import 'Chat_Service.dart';

import '../../core/navigation.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../views/chat/ChatView.dart';
import '../../views/chat/ListaConversacionesView.dart';
import '../../views/llamadas/SubtitulosLlamadaView.dart';

// ==========================================
// CONFIGURACIÓN DE NOTIFICACIONES
// ==========================================

const String _accionAceptar = 'aceptar';
const String _accionRechazar = 'rechazar';

const int _idNotificacionLlamada = 9999;

const AndroidNotificationChannel _canalMensajes =
    AndroidNotificationChannel(
  'talkia_mensajes',
  'Mensajes de Talkia',
  description: 'Notificaciones de mensajes nuevos',
  importance: Importance.high,
  playSound: true,
  enableVibration: true,
);

const AndroidNotificationChannel _canalLlamadas =
    AndroidNotificationChannel(
  'talkia_llamadas',
  'Llamadas de Talkia',
  description: 'Avisos de llamadas entrantes',
  importance: Importance.max,
  playSound: true,
  enableVibration: true,
);

final FlutterLocalNotificationsPlugin
    _notificacionesLocales =
    FlutterLocalNotificationsPlugin();

// ==========================================
// VALIDAR VIGENCIA DE LA LLAMADA
// ==========================================

bool _llamadaVigente(Map<String, dynamic> data) {
  final valor = data['fecha'];

  if (valor == null) return true;

  final fecha = DateTime.tryParse(valor.toString());

  if (fecha == null) return false;

  final diferencia = DateTime.now().difference(fecha);

  return diferencia.inSeconds >= -5 &&
      diferencia.inSeconds < 45;
}

// ==========================================
// MOSTRAR LLAMADA ENTRANTE
// ==========================================

Future<void> _mostrarNotificacionLlamada(
  Map<String, dynamic> data, {
  bool segundoPlano = false,
}) async {
  if (!_llamadaVigente(data)) return;

  if (segundoPlano) {
    const android =
        AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    await _notificacionesLocales.initialize(
      const InitializationSettings(
        android: android,
      ),
    );
  }

  await _notificacionesLocales
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(_canalLlamadas);

  final remitente =
      (data['remitenteNombre'] ?? 'Un contacto')
          .toString();

  final esGrupo =
      data['esGrupo'].toString() == 'true';

  final nombreGrupo =
      (data['nombreGrupo'] ?? '').toString();

  final cuerpo = esGrupo && nombreGrupo.isNotEmpty
      ? '$remitente te invita a una llamada en $nombreGrupo'
      : '$remitente te está llamando por Talkia';

  await _notificacionesLocales.show(
    _idNotificacionLlamada,

    esGrupo
        ? 'Videollamada grupal'
        : 'Llamada entrante',

    cuerpo,

    NotificationDetails(
      android: AndroidNotificationDetails(
        _canalLlamadas.id,
        _canalLlamadas.name,

        channelDescription:
            _canalLlamadas.description,

        importance: Importance.max,
        priority: Priority.max,

        category: AndroidNotificationCategory.call,

        fullScreenIntent: true,

        playSound: true,
        enableVibration: true,

        timeoutAfter: 45000,

        actions: const [
          AndroidNotificationAction(
            _accionAceptar,
            'Aceptar',
            showsUserInterface: true,
            cancelNotification: true,
          ),

          AndroidNotificationAction(
            _accionRechazar,
            'Rechazar',
            cancelNotification: true,
          ),
        ],
      ),
    ),

    payload: jsonEncode({
      ...data,
      'tipo': 'llamada',
    }),
  );
}

// ==========================================
// NOTIFICACIONES EN SEGUNDO PLANO
// ==========================================

@pragma('vm:entry-point')
Future<void> manejarPushEnSegundoPlano(
  RemoteMessage message,
) async {
  await Firebase.initializeApp();

  if (kIsWeb ||
      defaultTargetPlatform != TargetPlatform.android) {
    return;
  }

  if (message.data['tipo'] == 'llamada') {
    await _mostrarNotificacionLlamada(
      message.data,
      segundoPlano: true,
    );
  }

  // Los mensajes normales son mostrados
  // automáticamente por Firebase y Android.
}

// ==========================================
// SERVICIO PRINCIPAL
// ==========================================

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instancia =
      PushNotificationService._();

  bool _inicializado = false;

  Future<void>? _inicializacion;

  String? _usuarioId;

  bool _navegando = false;

  Map<String, dynamic>? _llamadaPendiente;
  Map<String, dynamic>? _mensajePendiente;

  StreamSubscription<RemoteMessage>? _mensajesSub;

  StreamSubscription<RemoteMessage>? _aperturaSub;

  StreamSubscription<String>? _tokenSub;

  // ==========================================
  // INICIALIZAR SERVICIO
  // ==========================================

  Future<void> inicializar(String usuarioId) async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    _usuarioId = usuarioId;

    try {
      if (!_inicializado) {
        final tarea =
            _inicializacion ??= _configurar();

        try {
          await tarea;
        } finally {
          _inicializacion = null;
        }
      }

      await _registrarToken();

      await procesarPendientes();

    } catch (e) {
      debugPrint(
        'Error inicializando notificaciones: $e',
      );
    }
  }

  // ==========================================
  // CONFIGURAR FIREBASE Y ANDROID
  // ==========================================

  Future<void> _configurar() async {
    const android =
        AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    await _notificacionesLocales.initialize(
      const InitializationSettings(
        android: android,
      ),

      onDidReceiveNotificationResponse:
          _alTocarNotificacion,
    );

    final androidPlugin = _notificacionesLocales
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    await androidPlugin
        ?.requestNotificationsPermission();

    await androidPlugin
        ?.createNotificationChannel(_canalMensajes);

    await androidPlugin
        ?.createNotificationChannel(_canalLlamadas);

    final messaging = FirebaseMessaging.instance;

    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Detectar apertura desde notificación local.
    final lanzamiento =
        await _notificacionesLocales
            .getNotificationAppLaunchDetails();

    if (lanzamiento?.didNotificationLaunchApp == true) {
      _procesarRespuesta(
        lanzamiento!.notificationResponse,
        enArranque: true,
      );
    }

    // Evitar listeners duplicados.
    await _mensajesSub?.cancel();
    await _aperturaSub?.cancel();
    await _tokenSub?.cancel();

    // Mensajes recibidos con la app abierta.
    _mensajesSub =
        FirebaseMessaging.onMessage.listen(
      (message) async {
        try {
          await _procesarMensajeRecibido(message);
        } catch (e) {
          debugPrint(
            'Error mostrando notificación: $e',
          );
        }
      },
    );

    // Notificación pulsada desde segundo plano.
    _aperturaSub =
        FirebaseMessaging.onMessageOpenedApp.listen(
      (message) {
        if (message.data['tipo'] == 'mensaje') {
          unawaited(
            _abrirConversacion(message.data),
          );
        }
      },
    );

    // Notificación pulsada con la app cerrada.
    final inicial =
        await messaging.getInitialMessage();

    if (inicial?.data['tipo'] == 'mensaje') {
      _mensajePendiente = inicial!.data;
    }

    // Registrar token para el usuario actual,
    // no para el primer usuario que inició sesión.
    _tokenSub = messaging.onTokenRefresh.listen(
      (nuevoToken) async {
        final usuarioId = _usuarioId;

        if (usuarioId == null) return;

        try {
          await UsuarioService.actualizarFcmToken(
            usuarioId: usuarioId,
            fcmToken: nuevoToken,
          );
        } catch (e) {
          debugPrint(
            'Error actualizando token FCM: $e',
          );
        }
      },
    );

    _inicializado = true;
  }

  // ==========================================
  // REGISTRAR TOKEN FCM
  // ==========================================

  Future<void> _registrarToken() async {
    final usuarioId = _usuarioId;

    if (usuarioId == null) return;

    try {
      final token =
          await FirebaseMessaging.instance.getToken();

      if (token == null ||
          _usuarioId != usuarioId) {
        return;
      }

      await UsuarioService.actualizarFcmToken(
        usuarioId: usuarioId,
        fcmToken: token,
      );

    } catch (e) {
      debugPrint(
        'No se pudo registrar el token FCM: $e',
      );
    }
  }

  // ==========================================
  // PROCESAR NOTIFICACIÓN RECIBIDA
  // ==========================================

  Future<void> _procesarMensajeRecibido(
    RemoteMessage message,
  ) async {
    if (_usuarioId == null) return;

    final data = message.data;

    final tipo = data['tipo'];

    if (tipo == 'llamada') {
      await _mostrarNotificacionLlamada(data);
      return;
    }

    if (tipo != 'mensaje') return;

    final titulo =
        message.notification?.title ??
        data['remitenteNombre']?.toString() ??
        'Talkia';

    final cuerpo =
        message.notification?.body ??
        (
          data['tipoMensaje'] == 'audio'
              ? 'Te envió una nota de voz'
              : 'Tienes un mensaje nuevo'
        );

    int idNotificacion =
        DateTime.now()
            .millisecondsSinceEpoch
            .remainder(2147483647);

    if (idNotificacion == _idNotificacionLlamada) {
      idNotificacion++;
    }

    await _notificacionesLocales.show(
      idNotificacion,
      titulo,
      cuerpo,

      NotificationDetails(
        android: AndroidNotificationDetails(
          _canalMensajes.id,
          _canalMensajes.name,

          channelDescription:
              _canalMensajes.description,

          importance: Importance.high,
          priority: Priority.high,

          playSound: true,
          enableVibration: true,

          visibility:
              NotificationVisibility.private,
        ),
      ),

      // Conservar todos los datos del chat.
      payload: jsonEncode({
        ...data,
        'tipo': 'mensaje',
      }),
    );
  }

  // ==========================================
  // TOCAR NOTIFICACIÓN LOCAL
  // ==========================================

  void _alTocarNotificacion(
    NotificationResponse respuesta,
  ) {
    _procesarRespuesta(
      respuesta,
      enArranque: false,
    );
  }

  void _procesarRespuesta(
    NotificationResponse? respuesta, {
    required bool enArranque,
  }) {
    final payload = respuesta?.payload;

    if (respuesta == null ||
        payload == null ||
        payload.isEmpty) {
      return;
    }

    if (respuesta.actionId == _accionRechazar) {
      _llamadaPendiente = null;

      unawaited(
        _notificacionesLocales.cancel(
          _idNotificacionLlamada,
        ),
      );

      return;
    }

    Map<String, dynamic> data;

    try {
      data = Map<String, dynamic>.from(
        jsonDecode(payload),
      );
    } catch (_) {
      return;
    }

    if (data['tipo'] == 'llamada') {
      if (!_llamadaVigente(data)) return;

      // Solo entrar al pulsar Aceptar.
      if (respuesta.actionId != _accionAceptar) {
        return;
      }

      if (enArranque || !_sesionDisponible()) {
        _llamadaPendiente = data;
        return;
      }

      unawaited(_unirseALlamada(data));

    } else if (data['tipo'] == 'mensaje') {
      if (enArranque || !_sesionDisponible()) {
        _mensajePendiente = data;
        return;
      }

      unawaited(_abrirConversacion(data));
    }
  }

  // ==========================================
  // VALIDAR SESIÓN ACTIVA
  // ==========================================

  bool _sesionDisponible() {
    final contexto = navigatorKey.currentContext;

    if (contexto == null || _usuarioId == null) {
      return false;
    }

    try {
      final auth =
          Provider.of<AuthViewModel>(
        contexto,
        listen: false,
      );

      return auth.usuario?.id == _usuarioId;

    } catch (_) {
      return false;
    }
  }

  // ==========================================
  // PROCESAR NOTIFICACIONES PENDIENTES
  // ==========================================

  Future<void> procesarPendientes() async {
    if (!_sesionDisponible() || _navegando) {
      return;
    }

    if (_llamadaPendiente != null) {
      final data = _llamadaPendiente!;

      _llamadaPendiente = null;

      if (_llamadaVigente(data)) {
        await _unirseALlamada(data);
      }
    }

    if (_mensajePendiente != null) {
      final data = _mensajePendiente!;

      _mensajePendiente = null;

      await _abrirConversacion(data);
    }
  }

  // ==========================================
  // ABRIR DIRECTAMENTE LA CONVERSACIÓN
  // ==========================================

  Future<void> _abrirConversacion(
    Map<String, dynamic> data,
  ) async {
    if (!_sesionDisponible() || _navegando) {
      _mensajePendiente = data;
      return;
    }

    final estado = navigatorKey.currentState;

    final usuarioId = _usuarioId;

    if (estado == null || usuarioId == null) {
      _mensajePendiente = data;
      return;
    }

    final conversacionId =
        (data['conversacionId'] ?? '').toString();

    _navegando = true;

    try {
      if (conversacionId.isEmpty) {
        await _abrirChats();
        return;
      }

      // Consultar las conversaciones reales
      // para verificar acceso y obtener sus datos.
      final conversaciones =
          await ChatService.obtenerConversaciones(
        usuarioId,
      );

      if (!_sesionDisponible() ||
          _usuarioId != usuarioId ||
          !estado.mounted) {
        return;
      }

      final coincidencias = conversaciones.where(
        (conv) => conv.id == conversacionId,
      );

      if (coincidencias.isEmpty) {
        await _abrirChats();
        return;
      }

      final conv = coincidencias.first;

      if (conv.esGrupo) {
        await estado.push(
          MaterialPageRoute(
            builder: (_) => ChatView(
              conversacionId: conv.id,
              titulo: conv.nombre ?? 'Grupo',
              esGrupo: true,
            ),
          ),
        );

      } else {
        final contactoId = conv.contactoId;

        if (contactoId == null) {
          await _abrirChats();
          return;
        }

        await estado.push(
          MaterialPageRoute(
            builder: (_) => ChatView(
              conversacionId: conv.id,
              otroUsuarioId: contactoId,
              otroUsuarioNombre:
                  conv.nombreConversacion,
            ),
          ),
        );
      }

    } catch (e) {
      debugPrint(
        'Error abriendo conversación: $e',
      );

      if (_sesionDisponible()) {
        await _abrirChats();
      }

    } finally {
      _navegando = false;
    }
  }

  // ==========================================
  // ACEPTAR VIDEOLLAMADA
  // ==========================================

  Future<void> _unirseALlamada(
    Map<String, dynamic> data,
  ) async {
    if (!_llamadaVigente(data)) return;

    if (!_sesionDisponible() || _navegando) {
      _llamadaPendiente = data;
      return;
    }

    final conversacionId =
        (data['conversacionId'] ?? '').toString();

    if (conversacionId.isEmpty) return;

    final estado = navigatorKey.currentState;

    final usuarioId = _usuarioId;

    if (estado == null || usuarioId == null) {
      _llamadaPendiente = data;
      return;
    }

    _navegando = true;

    try {
      await _notificacionesLocales.cancel(
        _idNotificacionLlamada,
      );

      final conversaciones =
          await ChatService.obtenerConversaciones(
        usuarioId,
      );

      if (!_sesionDisponible() ||
          _usuarioId != usuarioId ||
          !estado.mounted ||
          !_llamadaVigente(data)) {
        return;
      }

      final coincidencias = conversaciones.where(
        (conv) => conv.id == conversacionId,
      );

      if (coincidencias.isEmpty) {
        return;
      }

      final conv = coincidencias.first;

      await estado.push(
        MaterialPageRoute(
          builder: (_) => SubtitulosLlamadaView(
            conversacionId: conversacionId,

            otroUsuarioNombre: conv.esGrupo
                ? (conv.nombre ?? 'Grupo')
                : (
                    data['remitenteNombre'] ??
                    conv.nombreConversacion
                  ).toString(),

            esGrupo: conv.esGrupo,

            esEntrante: true,
          ),
        ),
      );

    } catch (e) {
      debugPrint(
        'Error aceptando llamada: $e',
      );

    } finally {
      _navegando = false;
    }
  }

  // ==========================================
  // ABRIR LISTA DE CHATS
  // ==========================================

  Future<void> _abrirChats() async {
    if (!_sesionDisponible()) return;

    final estado = navigatorKey.currentState;

    if (estado == null) return;

    await estado.push(
      MaterialPageRoute(
        builder: (_) =>
            const ListaConversacionesView(),
      ),
    );
  }

  // ==========================================
  // LIMPIAR NOTIFICACIONES AL CERRAR SESIÓN
  // ==========================================

  Future<void> cerrarSesion() async {
    _usuarioId = null;

    _llamadaPendiente = null;
    _mensajePendiente = null;

    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    try {
      await _notificacionesLocales.cancelAll();

      await FirebaseMessaging.instance.deleteToken();

    } catch (e) {
      debugPrint(
        'Error limpiando notificaciones: $e',
      );
    }
  }
}
