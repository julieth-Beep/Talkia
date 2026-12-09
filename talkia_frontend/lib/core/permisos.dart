import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// TAL-25: autorización explícita para usar micrófono y cámara.
///
/// Antes de pedir el permiso del sistema se explica para qué se usa. Si el
/// usuario lo bloqueó de forma permanente se ofrece abrir los ajustes de la
/// app (el sistema ya no vuelve a mostrar su propio diálogo). En web no se usa
/// permission_handler: el navegador pide el permiso por su cuenta.
class PermisosService {
  PermisosService._();

  static Future<bool> asegurarMicrofono(BuildContext context, {String? motivo}) {
    return _asegurar(
      context,
      permisos: const [Permission.microphone],
      titulo: 'Permiso de micrófono',
      motivo: motivo ?? 'Talkia usa el micrófono para grabar tus notas de voz y entender lo que dices.',
    );
  }

  static Future<bool> asegurarCamaraYMicrofono(BuildContext context, {String? motivo}) {
    return _asegurar(
      context,
      permisos: const [Permission.camera, Permission.microphone],
      titulo: 'Permisos de cámara y micrófono',
      motivo: motivo ??
          'Talkia usa la cámara y el micrófono para que la otra persona te vea y te escuche en la videollamada.',
    );
  }

  static Future<bool> _asegurar(
    BuildContext context, {
    required List<Permission> permisos,
    required String titulo,
    required String motivo,
  }) async {
    if (kIsWeb) return true;

    Future<List<PermissionStatus>> estados() async => [for (final p in permisos) await p.status];

    var actuales = await estados();
    if (actuales.every((s) => s.isGranted || s.isLimited)) return true;
    if (!context.mounted) return false;

    if (actuales.any((s) => s.isPermanentlyDenied || s.isRestricted)) {
      await _ofrecerAjustes(context, titulo);
      return false;
    }

    final continuar = await _dialogo(
      context,
      titulo: titulo,
      mensaje: motivo,
      confirmar: 'Continuar',
      cancelar: 'Ahora no',
    );
    if (continuar != true) return false;

    for (final p in permisos) {
      await p.request();
    }
    actuales = await estados();
    if (actuales.every((s) => s.isGranted || s.isLimited)) return true;

    if (!context.mounted) return false;
    if (actuales.any((s) => s.isPermanentlyDenied)) {
      await _ofrecerAjustes(context, titulo);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sin ese permiso no se puede usar esta función.')),
      );
    }
    return false;
  }

  static Future<void> _ofrecerAjustes(BuildContext context, String titulo) async {
    final abrir = await _dialogo(
      context,
      titulo: titulo,
      mensaje: 'El permiso está bloqueado. Actívalo en los ajustes de la app para poder usar esta función.',
      confirmar: 'Abrir ajustes',
      cancelar: 'Cancelar',
    );
    if (abrir == true) await openAppSettings();
  }

  static Future<bool?> _dialogo(
    BuildContext context, {
    required String titulo,
    required String mensaje,
    required String confirmar,
    required String cancelar,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Text(mensaje),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelar)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirmar)),
        ],
      ),
    );
  }
}
