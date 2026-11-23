import 'package:flutter/material.dart';

/// Opción con ícono circular verde, idéntica al `_buildOpcionConIconoVerde`
/// que estaba duplicado en DetallesContactoView y DetallesGrupoView.
///
/// Los colores se pasan como parámetros para conservar la paleta original
/// de cada view (en DetallesContactoView y DetallesGrupoView el "verde" es
/// distinto).
///
/// Uso:
/// ```dart
/// OpcionConIconoVerde(
///   icono: Icons.group_add,
///   texto: 'Añadir participantes',
///   onTap: () {},
///   verde: _verde,
///   onSurface: _onSurface,
///   onSurfaceVariant: _onSurfaceVariant,
/// )
/// ```
class OpcionConIconoVerde extends StatelessWidget {
  final IconData icono;
  final String texto;
  final String? subtitulo;
  final VoidCallback onTap;

  // Paleta
  final Color verde;
  final Color onSurface;
  final Color onSurfaceVariant;

  const OpcionConIconoVerde({
    super.key,
    required this.icono,
    required this.texto,
    this.subtitulo,
    required this.onTap,
    required this.verde,
    required this.onSurface,
    required this.onSurfaceVariant,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: verde, shape: BoxShape.circle),
              child: Icon(icono, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 16),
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
