import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'views/auth/login_view.dart';
import 'views/auth/welcome_view.dart'; // <-- IMPORTACIÓN AGREGADA
import 'viewmodels/auth_viewmodel.dart';
import 'viewmodels/chat_viewmodel.dart';
import 'viewmodels/admin_viewmodel.dart';
import 'theme_controller.dart';
import 'views/principal/OnboardingView.dart';
import 'views/home/InicioIngreso.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await themeController.cargarTema(); 
  runApp(const TalkiaApp());
}

class TalkiaApp extends StatelessWidget {
  const TalkiaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => AuthViewModel()),
        ChangeNotifierProvider(create: (context) => ChatViewModel()),
        ChangeNotifierProvider(create: (_) => AdminViewModel()),
      ],
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeController.modeNotifier,
        builder: (context, modo, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Talkia',
            themeMode: modo,
            theme: ThemeData(
              useMaterial3: true,
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF2A14B4),
                brightness: Brightness.light,
              ),
            ),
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

/// Decide qué pantalla mostrar según si hay sesión o no.
class _AuthWrapper extends StatelessWidget {
  const _AuthWrapper();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();

    // Si ya hay usuario logueado → ir al home principal
    if (auth.usuario != null) {
      return const InicioIngresoView();
    }

    // Si NO hay sesión → mostrar el onboarding primero
    // (Y desde el onboarding, el botón "Crear cuenta" llevará al WelcomeView)
    return const OnboardingView();
  }
}