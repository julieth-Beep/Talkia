import 'package:flutter/material.dart';

/// Opción de lista estilo "ajustes", idéntica al `_buildOpcionLista` que
/// estaba duplicado en DetallesContactoView y DetallesGrupoView.
///
/// Los colores se pasan como parámetros para conservar la paleta original
/// de cada view.
///
/// Uso:
/// ```dart
/// OpcionLista(
///   icono: Icons.notifications_none,
///   texto: 'Notificaciones',
///   onTap: () {},
///   onSurfaceVariant: _onSurfaceVariant,
///   onSurface: _onSurface,
/// )
/// ```
class OpcionLista extends StatelessWidget {
  final IconData icono;
  final String texto;
  final String? subtitulo;
  final VoidCallback onTap;

  // Paleta
  final Color onSurfaceVariant;
  final Color onSurface;

  const OpcionLista({
    super.key,
    required this.icono,
    required this.texto,
    this.subtitulo,
    required this.onTap,
    required this.onSurfaceVariant,
    required this.onSurface,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        child: Row(
          children: [
            Icon(icono, color: onSurfaceVariant, size: 26),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    texto,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: onSurface,
                    ),
                  ),
                  if (subtitulo != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitulo!,
                      style: TextStyle(
                        fontSize: 13,
                        color: onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
