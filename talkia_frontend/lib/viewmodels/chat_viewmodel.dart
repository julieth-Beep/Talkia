import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../data/models/Mensaje_Model.dart';
import '../data/models/Conversacion_Model.dart';
import '../data/services/Chat_Service.dart';

class ChatViewModel extends ChangeNotifier {
  bool _isLoading = false;
  String? _errorMessage;

  List<MensajeModel> _mensajes = [];
  List<ConversacionModel> _conversaciones = [];

  Timer? _pollingTimer;

  String? _conversacionEscuchada;
  String? _userIdActual;

  bool _disposed = false;
  bool _consultandoMensajes = false;
  bool _recargaPendiente = false;

  int _generacionEscucha = 0;

  final Set<String> _transcribiendoIds = {};

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  List<MensajeModel> get mensajes => _mensajes;

  List<ConversacionModel> get conversaciones => _conversaciones;

  // ==========================================
  // NOTIFICAR CAMBIOS DE FORMA SEGURA
  // ==========================================

  void _notificar() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    _notificar();
  }

  void _setLoading(bool value) {
    _isLoading = value;

    if (value) {
      _errorMessage = null;
    }

    _notificar();
  }

  void _setError(String message) {
    _isLoading = false;
    _errorMessage = message;
    _notificar();
  }

  String _limpiarError(Object error) {
    return error.toString().replaceFirst(
      'Exception: ',
      '',
    );
  }

  // ==========================================
  // ENVIAR MENSAJES DE TEXTO
  // ==========================================

  Future<bool> enviarMensaje({
    required String conversacionId,
    required String remitenteId,
    required String texto,
  }) async {
    if (texto.trim().isEmpty || _disposed) {
      return false;
    }

    _errorMessage = null;

    try {
      final mensaje = await ChatService.enviarMensaje(
        conversacionId: conversacionId,
        remitenteId: remitenteId,
        texto: texto.trim(),
      );

      _agregarMensajeLocal(mensaje);

      await _cargarMensajes(conversacionId);

      return true;

    } catch (e) {
      _errorMessage = _limpiarError(e);

      _notificar();

      return false;
    }
  }

  // ==========================================
  // AGREGAR MENSAJE SIN ESPERAR AL POLLING
  // ==========================================

  void _agregarMensajeLocal(MensajeModel mensaje) {
    if (_disposed ||
        mensaje.conversacionId !=
            _conversacionEscuchada) {
      return;
    }

    final existe = _mensajes.any(
      (m) => m.id == mensaje.id,
    );

    if (!existe) {
      _mensajes = [
        ..._mensajes,
        mensaje,
      ];

      _mensajes.sort(
        (a, b) => a.fecha.compareTo(b.fecha),
      );

      _notificar();
    }
  }

  // ==========================================
  // ESCUCHA AUTOMÁTICA DE MENSAJES
  // ==========================================

  void iniciarEscuchaMensajes(
    String conversacionId, {
    String? userId,
  }) {
    if (_disposed) return;

    _pollingTimer?.cancel();

    _generacionEscucha++;

    _userIdActual = userId ?? _userIdActual; // 👈 AGREGADO

    if (_conversacionEscuchada != conversacionId) {
      _mensajes = [];
    }

    _conversacionEscuchada = conversacionId;

    _errorMessage = null;

    _notificar();

    unawaited(
      _cargarMensajes(conversacionId),
    );

    // Mantener 15 segundos para controlar
    // el consumo de lecturas de Firebase.
    _pollingTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) {
        if (!_disposed &&
            _conversacionEscuchada ==
                conversacionId) {
          unawaited(
            _cargarMensajes(conversacionId),
          );
        }
      },
    );
  }

  // ==========================================
  // CARGAR MENSAJES DEL BACKEND
  // ==========================================

  Future<void> _cargarMensajes(
    String conversacionId,
  ) async {
    if (_disposed ||
        _conversacionEscuchada != conversacionId) {
      return;
    }

    if (_consultandoMensajes) {
      _recargaPendiente = true;
      return;
    }

    _consultandoMensajes = true;

    final generacion = _generacionEscucha;

    try {
      final nuevos =
          await ChatService.obtenerMensajes(
        conversacionId,
        userId: _userIdActual, // 👈 CORREGIDO (con guion bajo)
      );

      // Evitar que una respuesta antigua
      // aparezca en otra conversación.
      if (_disposed ||
          _conversacionEscuchada !=
              conversacionId ||
          generacion != _generacionEscucha) {
        return;
      }

      nuevos.sort(
        (a, b) => a.fecha.compareTo(b.fecha),
      );

      if (_hayCambios(nuevos)) {
        _mensajes = nuevos;

        _notificar();
      }

    } catch (e) {
      if (_disposed ||
          generacion != _generacionEscucha) {
        return;
      }

      final errorStr = e.toString();
      if (errorStr.contains('RESOURCE_EXHAUSTED') ||
          errorStr.contains('Quota exceeded') ||
          errorStr.contains('Límite de uso de Firebase')) {

        debugPrint(
          'Cuota de Firestore agotada. '
          'Consultas automáticas pausadas.',
        );

        _errorMessage =
            'Límite de uso de Firebase alcanzado. '
            'Intenta más tarde.';

        _pollingTimer?.cancel();
        _pollingTimer = null;

        _recargaPendiente = false;

        _notificar();

      } else {
        debugPrint(
          'Error actualizando mensajes: $e',
        );
      }

    } finally {
      _consultandoMensajes = false;

      if (_recargaPendiente && !_disposed) {
        _recargaPendiente = false;

        final actual = _conversacionEscuchada;

        if (actual != null) {
          unawaited(
            _cargarMensajes(actual),
          );
        }
      }
    }
  }

  // ==========================================
  // ACTUALIZAR MENSAJES MANUALMENTE
  // ==========================================

  Future<void> actualizarMensajes() async {
    final conversacionId =
        _conversacionEscuchada;

    if (conversacionId == null) return;

    await _cargarMensajes(conversacionId);
  }

  // ==========================================
  // DETECTAR CAMBIOS REALES
  // ==========================================

  bool _hayCambios(
    List<MensajeModel> nuevos,
  ) {
    if (nuevos.length != _mensajes.length) {
      return true;
    }

    for (int i = 0; i < nuevos.length; i++) {
      final anterior = _mensajes[i];
      final nuevo = nuevos[i];

      if (anterior.id != nuevo.id ||
          anterior.conversacionId !=
              nuevo.conversacionId ||
          anterior.remitenteId != nuevo.remitenteId ||
          anterior.leido != nuevo.leido ||
          anterior.textoOriginal !=
              nuevo.textoOriginal ||
          anterior.audioUrl != nuevo.audioUrl ||
          anterior.tipo != nuevo.tipo ||
          anterior.fecha != nuevo.fecha ||
          anterior.remitenteNombre !=
              nuevo.remitenteNombre ||
          anterior.idiomaOriginal !=
              nuevo.idiomaOriginal) {
        return true;
      }

      if (!_mapasIguales(
        anterior.textoTraducido,
        nuevo.textoTraducido,
      )) {
        return true;
      }
    }

    return false;
  }

  bool _mapasIguales(
    Map<String, String> anterior,
    Map<String, String> nuevo,
  ) {
    if (anterior.length != nuevo.length) {
      return false;
    }

    for (final entrada in anterior.entries) {
      if (nuevo[entrada.key] != entrada.value) {
        return false;
      }
    }

    return true;
  }

  // ==========================================
  // DETENER ESCUCHA
  // ==========================================

  void detenerEscuchaMensajes() {
    _pollingTimer?.cancel();

    _pollingTimer = null;

    _conversacionEscuchada = null;

    _recargaPendiente = false;

    _generacionEscucha++;
  }

  // ==========================================
  // OBTENER O CREAR CONVERSACIÓN
  // ==========================================

  Future<ConversacionModel?>
      obtenerOCrearConversacion({
    required String uid1,
    required String uid2,
  }) async {
    _setLoading(true);

    try {
      final conversacion =
          await ChatService.obtenerOCrearConversacion(
        uid1: uid1,
        uid2: uid2,
      );

      _setLoading(false);

      return conversacion;

    } catch (e) {
      _setError(_limpiarError(e));

      return null;
    }
  }

  // ==========================================
  // CARGAR LISTA DE CONVERSACIONES
  // ==========================================

  Future<void> cargarConversaciones(
    String uid,
  ) async {
    _setLoading(true);

    try {
      final resultado =
          await ChatService.obtenerConversaciones(uid);

      if (_disposed) return;

      resultado.sort(
        (a, b) => b.fechaActualizacion.compareTo(
          a.fechaActualizacion,
        ),
      );

      _conversaciones = resultado;

      _setLoading(false);

    } catch (e) {
      _setError(_limpiarError(e));
    }
  }

  // ==========================================
  // MARCAR MENSAJES COMO LEÍDOS
  // ==========================================

  Future<void> marcarComoLeidos({
    required String conversacionId,
    required String userId,
  }) async {
    if (_disposed) return;

    try {
      await ChatService.marcarComoLeidos(
        conversacionId: conversacionId,
        userId: userId,
      );

      // Volver a consultar el estado confirmado
      // por el backend.
      await _cargarMensajes(conversacionId);

    } catch (e) {
      debugPrint(
        'Error marcando mensajes como leídos: $e',
      );

      rethrow;
    }
  }

  // ==========================================
  // OBTENER TEXTO TRADUCIDO
  // ==========================================

  String obtenerTextoTraducido(
    MensajeModel mensaje,
    String idiomaUsuario,
  ) {
    return mensaje.textoTraducido[idiomaUsuario] ??
        mensaje.textoOriginal ??
        '';
  }

  bool esMensajePropio(
    MensajeModel mensaje,
    String userId,
  ) {
    return mensaje.remitenteId == userId;
  }

  // ==========================================
  // ENVIAR AUDIO DESDE MÓVIL
  // ==========================================

  Future<bool> enviarMensajeAudio({
    required String conversacionId,
    required String remitenteId,
    required File archivoAudio,
  }) async {
    if (_disposed) return false;

    _errorMessage = null;

    try {
      final mensaje =
          await ChatService.enviarMensajeAudio(
        conversacionId: conversacionId,
        remitenteId: remitenteId,
        archivoAudio: archivoAudio,
      );

      _agregarMensajeLocal(mensaje);

      await _cargarMensajes(conversacionId);

      return true;

    } catch (e) {
      _errorMessage = _limpiarError(e);

      _notificar();

      return false;
    }
  }

  // ==========================================
  // ENVIAR AUDIO DESDE WEB
  // ==========================================

  Future<bool> enviarMensajeAudioBytes({
    required String conversacionId,
    required String remitenteId,
    required Uint8List audioBytes,
    required String nombreArchivo,
  }) async {
    if (_disposed) return false;

    _errorMessage = null;

    try {
      final mensaje =
          await ChatService.enviarMensajeAudioBytes(
        conversacionId: conversacionId,
        remitenteId: remitenteId,
        audioBytes: audioBytes,
        nombreArchivo: nombreArchivo,
      );

      _agregarMensajeLocal(mensaje);

      await _cargarMensajes(conversacionId);

      return true;

    } catch (e) {
      _errorMessage = _limpiarError(e);

      _notificar();

      return false;
    }
  }

  // ==========================================
  // CREAR GRUPOS
  // ==========================================

  Future<ConversacionModel?> crearGrupo({
    required String creadorId,
    required String nombre,
    required List<String> participantes,
    Uint8List? fotoBytes,
    String? nombreArchivoFoto,
  }) async {
    _setLoading(true);

    try {
      final grupo = await ChatService.crearGrupo(
        nombre: nombre,
        creadorId: creadorId,
        participantes: participantes,
        fotoBytes: fotoBytes,
        nombreArchivoFoto: nombreArchivoFoto,
      );

      _setLoading(false);

      return grupo;

    } catch (e) {
      _setError(_limpiarError(e));

      return null;
    }
  }

  // ==========================================
  // EDITAR GRUPO
  // ==========================================

  Future<ConversacionModel?> editarGrupo({
    required String conversacionId,
    String? nombre,
    Uint8List? fotoBytes,
    String? nombreArchivoFoto,
  }) async {
    if (_disposed) return null;

    try {
      return await ChatService.editarGrupo(
        conversacionId: conversacionId,
        nombre: nombre,
        fotoBytes: fotoBytes,
        nombreArchivoFoto: nombreArchivoFoto,
      );
    } catch (e) {
      _errorMessage = _limpiarError(e);
      _notificar();
      return null;
    }
  }

  // ==========================================
  // ELIMINAR MENSAJES
  // ==========================================

  Future<bool> eliminarMensaje(
    String mensajeId,
    String userId,
    bool paraTodos,
  ) async {
    if (_disposed) return false;

    _errorMessage = null;

    try {
      await ChatService.eliminarMensaje(
        mensajeId,
        userId,
        paraTodos,
      );

      if (_disposed) return true;

      _mensajes.removeWhere(
        (m) => m.id == mensajeId,
      );

      _notificar();

      return true;

    } catch (e) {
      _errorMessage =
          'Error al eliminar: ${_limpiarError(e)}';

      _notificar();

      return false;
    }
  }

  // ==========================================
  // VACIAR CONVERSACIÓN
  // ==========================================

  Future<bool> vaciarConversacion(
    String conversacionId, {
    String? userId,
  }) async {
    if (_disposed) return false;

    _errorMessage = null;

    try {
      // Pasar el userId para que el backend sepa
      // que es "vaciar solo para mí".
      await ChatService.vaciarConversacion(
        conversacionId,
        userId: userId,
      );

      if (_disposed) return true;

      if (_conversacionEscuchada ==
          conversacionId) {
        _mensajes = [];
      }

      _notificar();

      return true;

    } catch (e) {
      _errorMessage =
          'Error al vaciar: ${_limpiarError(e)}';

      _notificar();

      return false;
    }
  }

  // ==========================================
  // ESTADO DE TRANSCRIPCIÓN
  // ==========================================

  bool estaTranscribiendo(String? mensajeId) {
    if (mensajeId == null) return false;

    return _transcribiendoIds.contains(
      mensajeId,
    );
  }

  // ==========================================
  // TRANSCRIBIR Y TRADUCIR AUDIO
  // ==========================================

  Future<void> transcribirAudio({
    required String mensajeId,
    required String userId,
  }) async {
    if (_disposed ||
        _transcribiendoIds.contains(mensajeId)) {
      return;
    }

    _errorMessage = null;

    _transcribiendoIds.add(mensajeId);

    _notificar();

    try {
      final actualizado =
          await ChatService.transcribirMensajeAudio(
        mensajeId: mensajeId,
        userId: userId,
      );

      if (_disposed) return;

      final idx = _mensajes.indexWhere(
        (m) => m.id == mensajeId,
      );

      if (idx != -1) {
        _mensajes[idx] = actualizado;

        _notificar();
      }

    } catch (e) {
      _errorMessage = _limpiarError(e);

      _notificar();

    } finally {
      _transcribiendoIds.remove(mensajeId);

      _notificar();
    }
  }

  // ==========================================
  // PARTICIPANTES DE GRUPO
  // ==========================================

  Future<bool> agregarParticipanteGrupo({
    required String conversacionId,
    required String uid,
  }) async {
    if (_disposed) return false;

    try {
      await ChatService.agregarParticipanteGrupo(
        conversacionId: conversacionId,
        uid: uid,
      );
      return true;
    } catch (e) {
      _errorMessage = _limpiarError(e);
      _notificar();
      return false;
    }
  }

  Future<bool> eliminarParticipanteGrupo({
    required String conversacionId,
    required String uid,
  }) async {
    if (_disposed) return false;

    try {
      await ChatService.eliminarParticipanteGrupo(
        conversacionId: conversacionId,
        uid: uid,
      );
      return true;
    } catch (e) {
      _errorMessage = _limpiarError(e);
      _notificar();
      return false;
    }
  }

  // ==========================================
  // LIBERAR RECURSOS
  // ==========================================

  @override
  void dispose() {
    _disposed = true;

    detenerEscuchaMensajes();

    _transcribiendoIds.clear();

    super.dispose();
  }
}