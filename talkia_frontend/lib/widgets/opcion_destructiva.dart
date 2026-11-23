import 'package:flutter/material.dart';

/// Opción destructiva (texto e ícono en rojo), idéntica al
/// `_buildOpcionDestructiva` que estaba duplicado en DetallesContactoView y
/// DetallesGrupoView.
///
/// Uso:
/// ```dart
/// OpcionDestructiva(
///   icono: Icons.block,
///   texto: 'Bloquear a ${widget.nombre}',
///   onTap: _bloquearContacto,
///   error: _error,
/// )
/// ```
class OpcionDestructiva extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback onTap;
  final Color error;

  const OpcionDestructiva({
    super.key,
    required this.icono,
    required this.texto,
    required this.onTap,
    required this.error,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        child: Row(
          children: [
            Icon(icono, color: error, size: 26),
            const SizedBox(width: 20),
            Expanded(
              child: Text(
                texto,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: error,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
