import 'package:flutter/material.dart';

/// Avatar fallback que muestra el ícono [Icons.person] con un color y tamaño
/// configurables.
///
/// Antes estaba duplicado como `_avatarPersona()` en ContactosView,
/// ListaConversacionesView, MisContactosView, CrearGrupoView y
/// DetallesGrupoView, con pequeñas diferencias de color (`_accent`, `_primary`,
/// o un color fijo). Aquí se le pasa el color como parámetro para que cada
/// view siga usando el mismo color que tenía antes — el diseño NO cambia.
///
/// Uso:
/// ```dart
/// AvatarPersona(color: _accent)
/// AvatarPersona(color: _primary, size: 28)
/// ```
class AvatarPersona extends StatelessWidget {
  final Color color;
  final double size;

  const AvatarPersona({
    super.key,
    required this.color,
    this.size = 22,
  });

  @override
  Widget build(BuildContext context) {
    return Icon(Icons.person, color: color, size: size);
  }
}
