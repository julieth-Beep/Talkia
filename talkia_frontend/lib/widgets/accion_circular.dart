import 'package:flutter/material.dart';

/// Botón de acción circular con texto debajo, idéntico al `_buildAccionCircular`
/// que estaba duplicado en DetallesContactoView y DetallesGrupoView.
///
/// Los colores se reciben como parámetros para que cada view conserve su
/// paleta original (sin cambios visuales).
///
/// Uso:
/// ```dart
/// AccionCircular(
///   icono: Icons.videocam_outlined,
///   texto: 'Video',
///   onTap: _videollamada,
///   cargando: _conectandoLlamada,
///   primaryColor: _primary,
///   surfaceContainerLow: _surfaceContainerLow,
///   onSurfaceVariant: _onSurfaceVariant,
/// )
/// ```
class AccionCircular extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback? onTap;
  final bool cargando;

  // Paleta — se pasa desde la view para NO cambiar el diseño
  final Color primaryColor;
  final Color surfaceContainerLow;
  final Color onSurfaceVariant;

  const AccionCircular({
    super.key,
    required this.icono,
    required this.texto,
    this.onTap,
    this.cargando = false,
    required this.primaryColor,
    required this.surfaceContainerLow,
    required this.onSurfaceVariant,
  });

  @override
  Widget build(BuildContext context) {
    final deshabilitado = onTap == null;
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Opacity(
            opacity: deshabilitado ? 0.5 : 1.0,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: surfaceContainerLow,
                shape: BoxShape.circle,
              ),
              child: cargando
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: primaryColor,
                      ),
                    )
                  : Icon(icono, color: primaryColor, size: 24),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          texto,
          style: TextStyle(
            fontSize: 12,
            color: onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
