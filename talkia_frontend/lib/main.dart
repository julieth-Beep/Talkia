
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:provider/provider.dart';

import 'data/services/push_notification_service.dart';

import 'viewmodels/auth_viewmodel.dart';
import 'viewmodels/chat_viewmodel.dart';
import 'viewmodels/admin_viewmodel.dart';

import 'theme_controller.dart';
import 'core/navigation.dart';

import 'views/principal/OnboardingView.dart';
import 'views/home/InicioIngreso.dart';

// ==========================================
// INICIALIZACIÓN DE TALKIA
// ==========================================

bool firebaseDisponible = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android) {
    try {
      await Firebase.initializeApp();

      FirebaseMessaging.onBackgroundMessage(
        manejarPushEnSegundoPlano,
      );

      firebaseDisponible = true;

      debugPrint(
        'Firebase inicializado correctamente.',
      );

    } catch (e) {
      firebaseDisponible = false;

      debugPrint(
        'Firebase Messaging no se pudo inicializar: $e',
      );
    }
  }

  // Cargar el tema guardado.
  await themeController.cargarTema();

  runApp(const TalkiaApp());
}

// ==========================================
// APLICACIÓN PRINCIPAL
// ==========================================

class TalkiaApp extends StatelessWidget {
  const TalkiaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthViewModel(),
        ),

        ChangeNotifierProvider(
          create: (_) => ChatViewModel(),
        ),

        ChangeNotifierProvider(
          create: (_) => AdminViewModel(),
        ),
      ],

      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeController.modeNotifier,

        builder: (context, modo, _) {
          return MaterialApp(
            navigatorKey: navigatorKey,

            debugShowCheckedModeBanner: false,

            title: 'Talkia',

            themeMode: modo,

            // TEMA CLARO ORIGINAL
            theme: ThemeData(
              useMaterial3: true,

              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF2A14B4),
                brightness: Brightness.light,
              ),
            ),

            // TEMA OSCURO ORIGINAL
            darkTheme: ThemeData(
              useMaterial3: true,

              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF2A14B4),
                brightness: Brightness.dark,
              ),
            ),

            home: const _AuthWrapper(),
          );
        },
      ),
    );
  }
}

// ==========================================
// CONTROL DE SESIÓN Y NOTIFICACIONES
// ==========================================

class _AuthWrapper extends StatefulWidget {
  const _AuthWrapper();

  @override
  State<_AuthWrapper> createState() =>
      _AuthWrapperState();
}

class _AuthWrapperState extends State<_AuthWrapper>
    with WidgetsBindingObserver {

  String? _usuarioAnterior;

  bool _sincronizando = false;
  bool _sincronizacionPendiente = false;

  // ==========================================
  // INICIALIZACIÓN
  // ==========================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
  }

  // ==========================================
  // SINCRONIZAR SESIÓN CON NOTIFICACIONES
  // ==========================================

  Future<void> _sincronizarSesion() async {
    if (!mounted || !firebaseDisponible) {
      return;
    }

    if (_sincronizando) {
      _sincronizacionPendiente = true;
      return;
    }

    final usuarioId =
        context.read<AuthViewModel>().usuario?.id;

    if (usuarioId == _usuarioAnterior) {
      return;
    }

    _sincronizando = true;

    try {
      final servicio =
          PushNotificationService.instancia;

      // Limpiar notificaciones del usuario anterior.
      if (_usuarioAnterior != null) {
        await servicio.cerrarSesion();
      }

      _usuarioAnterior = null;

      if (!mounted) return;

      final usuarioActual =
          context.read<AuthViewModel>().usuario?.id;

      // Inicializar notificaciones de la sesión actual.
      if (usuarioActual != null) {
        await servicio.inicializar(usuarioActual);

        _usuarioAnterior = usuarioActual;

        debugPrint(
          'Servicio de notificaciones inicializado.',
        );
      }

    } catch (e) {
      debugPrint(
        'Error sincronizando sesión: $e',
      );

    } finally {
      _sincronizando = false;

      if (_sincronizacionPendiente && mounted) {
        _sincronizacionPendiente = false;

        unawaited(_sincronizarSesion());
      }
    }
  }

  // ==========================================
  // CICLO DE VIDA DE LA APLICACIÓN
  // ==========================================

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    if (!mounted || !firebaseDisponible) {
      return;
    }

    if (state == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        unawaited(_sincronizarSesion());

        unawaited(
          PushNotificationService.instancia
              .procesarPendientes(),
        );
      });
    }
  }

  // ==========================================
  // LIBERAR RECURSOS
  // ==========================================

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    super.dispose();
  }

  // ==========================================
  // SELECCIONAR PANTALLA SEGÚN SESIÓN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();

    final usuarioId = auth.usuario?.id;

    if (firebaseDisponible &&
        usuarioId != _usuarioAnterior) {

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        unawaited(_sincronizarSesion());
      });
    }

    // Usuario autenticado.
    if (auth.usuario != null) {
      return const InicioIngresoView();
    }

    // Usuario sin sesión.
    return const OnboardingView();
  }
}
