import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Utilidad para completar URLs de imágenes/archivos del backend.
///
/// Antes estaba duplicada como `_completarUrl()` en 6 archivos (ChatView,
/// ContactosView, CrearGrupoView, DetallesContactoView, ListaConversacionesView,
/// MisContactosView, DetallesGrupoView). Ahora todos la usan desde aquí.
///
/// Uso:
/// ```dart
/// final fotoUrl = UrlHelper.completar(usuario.fotoUrl ?? '');
/// ```
class UrlHelper {
  static String completar(String url) {
    if (url.isEmpty) return '';
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    if (url.startsWith('/')) {
      if (kIsWeb) return "http://localhost:3000$url";
      if (Platform.isAndroid) return "http://127.0.0.1:3000$url";
      return "http://localhost:3000$url";
    }
    return url;
  }
}
