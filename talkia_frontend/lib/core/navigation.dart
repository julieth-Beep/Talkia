import 'package:flutter/material.dart';

/// Navigator global de la app. Vive en su propio archivo para que servicios
/// fuera del árbol de widgets (como push_notification_service.dart) puedan
/// abrir pantallas, p. ej. al aceptar una llamada desde la notificación.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
