import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/chat_viewmodel.dart';
import '../../data/services/Contacto_Service.dart';
import '../../data/models/Contacto_Model.dart';
import '../../widgets/avatar_persona.dart';
import '../../widgets/agregar_contacto_sheet.dart';
import '../../widgets/url_helper.dart';
import 'ChatView.dart';
import 'CrearGrupoView.dart';

class MisContactosView extends StatefulWidget {
  const MisContactosView({super.key});

  @override
  State<MisContactosView> createState() => _MisContactosViewState();
}

class _MisContactosViewState extends State<MisContactosView> {
  List<ContactoModel> _contactos = [];
  List<ContactoModel> _contactosFiltrados = [];
  bool _cargando = true;
  final TextEditingController _busquedaController = TextEditingController();

  // ─────────────── PALETA ───────────────
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _scaffoldBg => _isDark ? const Color(0xFF121316) : const Color(0xFFF8F9FA);
  Color get _accent => _isDark ? const Color(0xFFA5B4FC) : const Color(0xFF4F46E5);
  Color get _onSurface => _isDark ? const Color(0xFFE6E1E9) : const Color(0xFF1A1A1C);
  Color get _onSurfaceVariant => _isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
  Color get _onSurfaceTertiary => _isDark ? const Color(0xFF71717A) : const Color(0xFF9CA3AF);
  Color get _cardBg => _isDark ? const Color(0xFF1B1D24) : Colors.white;
  Color get _fieldFill => _isDark ? const Color(0xFF1B1D24) : Colors.white;
  Color get _accionBg => _isDark ? const Color(0xFF4A3A6E) : const Color.fromARGB(255, 214, 187, 250);
  Color get _danger => _isDark ? const Color(0xFFFFB4AB) : Colors.red;
  // ──────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _cargarContactos();
    _busquedaController.addListener(_filtrar);
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  Future<void> _cargarContactos() async {
    final auth = context.read<AuthViewModel>();
    if (auth.usuario?.id == null) return;

    try {
      final contactos =
          await ContactoService.listarContactos(auth.usuario!.id!);
      if (!mounted) return;
      setState(() {
        _contactos = contactos;
        _contactosFiltrados = contactos;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _cargando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error al cargar contactos: $e")),
      );
    }
  }

  void _filtrar() {
    final q = _busquedaController.text.trim().toLowerCase();
    if (q.isEmpty) {
      setState(() => _contactosFiltrados = _contactos);
      return;
    }
    setState(() {
      _contactosFiltrados = _contactos.where((c) {
        final nombre = c.nombrePersonalizado.toLowerCase();
        final username = (c.usuario?.username ?? "").toLowerCase();
        return nombre.contains(q) || username.contains(q);
      }).toList();
    });
  }

  Future<void> _abrirChatConContacto(ContactoModel contacto) async {
    if (contacto.usuario == null) return;

    final auth = context.read<AuthViewModel>();
    final chatVM = context.read<ChatViewModel>();

    final conversacion = await chatVM.obtenerOCrearConversacion(
      uid1: auth.usuario!.id!,
      uid2: contacto.usuario!.id,
    );

    if (!mounted || conversacion == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatView(
          conversacionId: conversacion.id,
          otroUsuarioId: contacto.usuario!.id,
          otroUsuarioNombre: contacto.nombrePersonalizado,
        ),
      ),
    );
    _cargarContactos();
  }

  Future<void> _eliminarContacto(ContactoModel contacto) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Eliminar contacto"),
        content: Text(
          "¿Eliminar a ${contacto.nombrePersonalizado} de tus contactos?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("Cancelar"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: _danger),
            child: const Text("Eliminar"),
          ),
        ],
      ),
    );

    if (confirmado == true) {
      try {
        await ContactoService.eliminarContacto(contacto.id);
        _cargarContactos();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Contacto eliminado")),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e")),
        );
      }
    }
  }

  Future<void> _crearNuevoGrupo() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CrearGrupoView()),
    );
    _cargarContactos();
  }

  Future<void> _agregarNuevoContacto() async {
    final auth = context.read<AuthViewModel>();
    if (auth.usuario?.id == null) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: _scaffoldBg,
      isScrollControlled: true,
      useSafeArea: true, // 👈 AÑADIDO: evita que el tap del nombre se filtre a la lista de atrás
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => AgregarContactoSheet(
        duenoId: auth.usuario!.id!,
        onContactoAgregado: () {
          Navigator.pop(sheetContext);
          _cargarContactos();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Contactos',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: _onSurface,
              ),
            ),
            if (!_cargando)
              Text(
                '${_contactos.length} contacto${_contactos.length == 1 ? '' : 's'}',
                style: TextStyle(
                  fontSize: 12,
                  color: _onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
        backgroundColor: _scaffoldBg,
        foregroundColor: _onSurface,
        elevation: 0,
        centerTitle: false,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _busquedaController,
              decoration: InputDecoration(
                hintText: "Buscar por nombre o @username...",
                prefixIcon: Icon(Icons.search, color: _onSurfaceVariant),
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
          Expanded(
            child: _cargando
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: _accent,
                    onRefresh: _cargarContactos,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      children: [
                        _buildAccionRapida(
                          icon: Icons.group_add,
                          color: _accionBg,
                          texto: "Nuevo grupo",
                          onTap: _crearNuevoGrupo,
                        ),
                        _buildAccionRapida(
                          icon: Icons.person_add,
                          color: _accionBg,
                          texto: "Nuevo contacto",
                          onTap: _agregarNuevoContacto,
                        ),
                        if (_contactosFiltrados.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.only(
                                top: 16, bottom: 8, left: 4),
                            child: Text(
                              "Contactos",
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _onSurfaceVariant,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                        if (_contactosFiltrados.isEmpty && !_cargando)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 60),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.person_outline,
                                    size: 64,
                                    color: _onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    "No hay contactos aún",
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: _onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    "Usa \"Nuevo contacto\" para agregar uno",
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: _onSurfaceTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          ..._contactosFiltrados.map((c) {
                            final username = c.usuario?.username ?? "";
                            final idioma =
                                c.usuario?.idiomaPredeterminado ?? "Español";
                            final fotoUrl =
                                UrlHelper.completar(c.usuario?.fotoUrl ?? '');

                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color: _cardBg,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black
                                        .withValues(alpha: 0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: ListTile(
                                leading: CircleAvatar(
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
                                title: Text(
                                  c.nombrePersonalizado,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: _onSurface,
                                  ),
                                ),
                                subtitle: Text(
                                  "@$username · $idioma",
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: _onSurfaceVariant,
                                  ),
                                ),
                                trailing: IconButton(
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: _onSurfaceVariant,
                                    size: 20,
                                  ),
                                  onPressed: () => _eliminarContacto(c),
                                ),
                                onTap: () => _abrirChatConContacto(c),
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccionRapida({
    required IconData icon,
    required Color color,
    required String texto,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
        leading: Container(
          width: 43,
          height: 43,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
        title: Text(
          texto,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: _onSurface,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
