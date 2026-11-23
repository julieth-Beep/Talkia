import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../data/services/Contacto_Service.dart';
import '../data/models/Contacto_Model.dart';
import 'avatar_persona.dart';
import 'url_helper.dart';

/// Bottom sheet para agregar un contacto con búsqueda y modal de nombre
/// personalizado.
///
/// Antes estaba duplicado idéntico como `_AgregarContactoSheet` (privado) en
/// ListaConversacionesView y MisContactosView. Ahora es público y se reutiliza.
///
/// El comportamiento, la lógica y el diseño son EXACTAMENTE los mismos que
/// tenía antes — solo se movió a su propio archivo.
///
/// Uso:
/// ```dart
/// showModalBottomSheet(
///   context: context,
///   ...
///   builder: (sheetContext) => AgregarContactoSheet(
///     duenoId: auth.usuario!.id!,
///     onContactoAgregado: () {
///       Navigator.pop(sheetContext);
///       _cargarConversaciones();
///     },
///   ),
/// );
/// ```
class AgregarContactoSheet extends StatefulWidget {
  final String duenoId;
  final VoidCallback onContactoAgregado;

  const AgregarContactoSheet({
    super.key,
    required this.duenoId,
    required this.onContactoAgregado,
  });

  @override
  State<AgregarContactoSheet> createState() => _AgregarContactoSheetState();
}

class _AgregarContactoSheetState extends State<AgregarContactoSheet> {
  final TextEditingController _busquedaController = TextEditingController();
  List<UsuarioContacto> _resultados = [];
  bool _cargando = true;
  bool _buscando = false;

  // ─────────────── PALETA ───────────────
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _onSurface => _isDark ? const Color(0xFFE6E1E9) : const Color(0xFF1A1A1C);
  Color get _onSurfaceVariant => _isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
  Color get _accent => _isDark ? const Color(0xFFA5B4FC) : const Color(0xFF4F46E5);
  Color get _cardBg => _isDark ? const Color(0xFF1B1D24) : Colors.white;
  Color get _fieldFill => _isDark ? const Color(0xFF1B1D24) : Colors.white;
  Color get _handle => _isDark ? const Color(0xFF3A3D4A) : Colors.grey.shade300;
  Color get _botonPrimario => _isDark ? const Color(0xFF4338CA) : const Color(0xFF4F46E5);
  // ──────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _buscarUsuarios("");
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  Future<void> _buscarUsuarios(String query) async {
    setState(() => _buscando = true);
    try {
      final resultados = await ContactoService.buscarUsuario(
        duenoId: widget.duenoId,
        query: query,
      );
      if (!mounted) return;
      setState(() {
        _resultados = resultados;
        _cargando = false;
        _buscando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _buscando = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Error al buscar usuarios")));
    }
  }

  Future<void> _mostrarModalNombrePersonalizado(UsuarioContacto usuario) async {
    debugPrint(
      "🟢 _mostrarModalNombrePersonalizado() llamado para ${usuario.username}",
    );

    final nombreController = TextEditingController(text: usuario.nombre);

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("¿Cómo quieres llamarlo?"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "${usuario.nombre} ${usuario.apellido}".trim(),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              "@${usuario.username}",
              style: TextStyle(color: _onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: nombreController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: "Ej: Mi amor, Mamá, Jefe...",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Este nombre solo lo verás tú.",
              style: TextStyle(color: _onSurfaceVariant, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("Cancelar"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _botonPrimario,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final nombre = nombreController.text.trim();
              if (nombre.isEmpty) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text("Escribe un nombre")),
                );
                return;
              }
              Navigator.pop(dialogContext, true);
            },
            child: const Text("Guardar"),
          ),
        ],
      ),
    );

    if (confirmado == true) {
      try {
        await ContactoService.agregarContacto(
          duenoId: widget.duenoId,
          contactoId: usuario.id,
          nombrePersonalizado: nombreController.text.trim(),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "${nombreController.text.trim()} agregado a tus contactos",
            ),
            backgroundColor: _botonPrimario,
          ),
        );
        widget.onContactoAgregado();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: _handle,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              "Agregar contacto",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _onSurface,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _busquedaController,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: (value) {
                Future.delayed(const Duration(milliseconds: 300), () {
                  if (_busquedaController.text == value) {
                    _buscarUsuarios(value);
                  }
                });
              },
              decoration: InputDecoration(
                hintText: "Buscar por @username, nombre o correo...",
                prefixIcon: Icon(Icons.search, color: _onSurfaceVariant),
                suffixIcon: _buscando
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
                filled: true,
                fillColor: _fieldFill,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _cargando
                ? const Center(child: CircularProgressIndicator())
                : _resultados.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        "No se encontraron usuarios.\nPrueba con otro @username o nombre.",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _onSurfaceVariant),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    itemCount: _resultados.length,
                    itemBuilder: (context, i) {
                      final u = _resultados[i];
                      final fotoUrl = UrlHelper.completar(u.fotoUrl ?? '');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            // ÚNICO onTap: cualquier parte del row abre el modal
                            onTap: () {
                              debugPrint("🔥 TAP EN ITEM: @${u.username}");
                              _mostrarModalNombrePersonalizado(u);
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor:
                                        _accent.withValues(alpha: 0.1),
                                    radius: 24,
                                    child: ClipOval(
                                      child: fotoUrl.isNotEmpty
                                          ? Image.network(
                                              fotoUrl,
                                              fit: BoxFit.cover,
                                              width: 48,
                                              height: 48,
                                              errorBuilder: (_, __, ___) =>
                                                  AvatarPersona(color: _accent),
                                            )
                                          : AvatarPersona(color: _accent),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          "${u.nombre} ${u.apellido}".trim(),
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: _onSurface,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          "@${u.username} · ${u.idiomaPredeterminado}",
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: _onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Tocar el ícono también abre el modal
                                  GestureDetector(
                                    onTap: () {
                                      debugPrint(
                                        "🔥 TAP EN ICONO: @${u.username}",
                                      );
                                      _mostrarModalNombrePersonalizado(u);
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: _accent
                                            .withValues(alpha: 0.1),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Icon(
                                        Icons.person_add_alt,
                                        size: 20,
                                        color: _accent,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
