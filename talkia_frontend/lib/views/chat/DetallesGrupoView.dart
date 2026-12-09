import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/chat_viewmodel.dart';
import '../../data/services/Chat_Service.dart';
import '../llamadas/SubtitulosLlamadaView.dart';
import '../../data/services/Usuario_Service.dart';
import '../../widgets/accion_circular.dart';
import '../../widgets/opcion_lista.dart';
import '../../widgets/opcion_icono_verde.dart';
import '../../widgets/opcion_destructiva.dart';
import '../../widgets/avatar_persona.dart';
import '../../widgets/url_helper.dart';
import 'EditarGrupoView.dart';
import '../../data/models/Conversacion_Model.dart';

class DetallesGrupoView extends StatefulWidget {
  final String nombre;
  final String? fotoUrl;
  final String? conversacionId;

  const DetallesGrupoView({
    super.key,
    required this.nombre,
    this.fotoUrl,
    this.conversacionId,
  });

  @override
  State<DetallesGrupoView> createState() => _DetallesGrupoViewState();
}

class _DetallesGrupoViewState extends State<DetallesGrupoView> {
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _primary =>
      _isDark ? const Color(0xFFBFC3FF) : const Color(0xFF2A14B4);
  Color get _surfaceContainerLow =>
      _isDark ? const Color(0xFF2A2D3A) : const Color(0xFFEFF4FF);
  Color get _onSurface =>
      _isDark ? const Color(0xFFE6E1E9) : const Color(0xFF0B1C30);
  Color get _onSurfaceVariant =>
      _isDark ? const Color(0xFFC6C4D0) : const Color(0xFF464554);
  Color get _error =>
      _isDark ? const Color(0xFFFFB4AB) : const Color(0xFFBA1A1A);
  Color get _scaffoldBg =>
      _isDark ? const Color(0xFF121316) : const Color(0xFFF8F9FA);
  Color get _appBarIcon =>
      _isDark ? const Color(0xFFE6E1E9) : const Color(0xFF1A1A1C);
  Color get _accent =>
      _isDark ? const Color(0xFFA5B4FC) : const Color(0xFF4F46E5);
  Color get _onSurfaceVariantSoft =>
      _isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
  Color get _verde =>
      _isDark ? const Color(0xFF34D399) : const Color(0xFF10B981);

  bool _conectandoLlamada = false;
  late String _nombre;
  String? _fotoUrl;
  ConversacionModel? _grupoActualizado;
  List<Map<String, dynamic>> _participantes = [];
  bool _cargandoParticipantes = true;

  @override
  void initState() {
    super.initState();
    _nombre = widget.nombre;
    _fotoUrl = widget.fotoUrl;
    if (widget.conversacionId != null) {
      _cargarParticipantes();
    } else {
      _cargandoParticipantes = false;
    }
  }

  Future<void> _cargarParticipantes() async {
    try {
      final participantes = await ChatService.obtenerParticipantes(
        widget.conversacionId!,
      );
      if (!mounted) return;
      setState(() {
        _participantes = participantes;
        _cargandoParticipantes = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _cargandoParticipantes = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error al cargar participantes: $e")),
      );
    }
  }

  Future<void> _videollamada() async {
    if (_conectandoLlamada) return;
    if (widget.conversacionId == null) return;

    final user = context.read<AuthViewModel>().usuario;
    if (user == null) return;

    setState(() => _conectandoLlamada = true);
    try {
      try { await UsuarioService.notificarLlamada(conversacionId: widget.conversacionId!); } catch (e) { debugPrint('Aviso de llamada no enviado: $e'); }
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SubtitulosLlamadaView(
            conversacionId: widget.conversacionId!,
            otroUsuarioNombre: widget.nombre,
            esGrupo: true,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("No se pudo iniciar la videollamada: $e")),
      );
    } finally {
      if (mounted) setState(() => _conectandoLlamada = false);
    }
  }

  // ─── VACIAR CHAT (solo para mí) ───
  Future<void> _vaciarChatGrupo() async {
    if (widget.conversacionId == null) return;

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Vaciar chat"),
        content: const Text(
          "¿Borrar todos los mensajes de este grupo solo para ti?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("Cancelar"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text("Vaciar"),
          ),
        ],
      ),
    );

    if (confirmado != true || !mounted) return;

    final userId = context.read<AuthViewModel>().usuario?.id;
    final ok = await context.read<ChatViewModel>().vaciarConversacion(
      widget.conversacionId!,
      userId: userId,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? "Chat vaciado" : "No se pudo vaciar el chat"),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pop(context, _grupoActualizado);
      },
      child: Scaffold(
        backgroundColor: _scaffoldBg,
        appBar: AppBar(
          backgroundColor: _scaffoldBg,
          foregroundColor: _onSurface,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: _onSurface),
            onPressed: () => Navigator.pop(context, _grupoActualizado),
          ),
          actions: [
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: _appBarIcon),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onSelected: (value) {
                if (value == 'editar_grupo') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => EditarGrupoView(
                        conversacionId: widget.conversacionId!,
                        nombreActual: _nombre,
                        fotoUrlActual: _fotoUrl,
                        participantesActuales: _participantes,
                      ),
                    ),
                  ).then((resultado) {
                    if (resultado is ConversacionModel && mounted) {
                      setState(() {
                        _grupoActualizado = resultado;
                        _nombre = resultado.nombre ?? _nombre;
                        _fotoUrl = resultado.fotoUrl ?? _fotoUrl;
                      });
                    }
                    _cargarParticipantes();
                  });
                } else if (value == 'ajustes') {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Ajustes — próximamente"),
                      duration: Duration(seconds: 2),
                    ),
                  );
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'editar_grupo',
                  child: Row(
                    children: [
                      Icon(Icons.edit, size: 20, color: _accent),
                      const SizedBox(width: 12),
                      const Text("Editar Grupo"),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'ajustes',
                  child: Row(
                    children: [
                      Icon(
                        Icons.settings_outlined,
                        size: 20,
                        color: _onSurfaceVariantSoft,
                      ),
                      const SizedBox(width: 12),
                      const Text("Ajustes"),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 20),
              _buildAvatar(),
              const SizedBox(height: 16),
              Text(
                _nombre,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: _onSurface,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${_participantes.length} participantes',
                style: TextStyle(fontSize: 16, color: _onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AccionCircular(
                    icono: Icons.videocam_outlined,
                    texto: 'Video',
                    onTap: _conectandoLlamada ? null : _videollamada,
                    cargando: _conectandoLlamada,
                    primaryColor: _primary,
                    surfaceContainerLow: _surfaceContainerLow,
                    onSurfaceVariant: _onSurfaceVariant,
                  ),
                  const SizedBox(width: 20),
                  AccionCircular(
                    icono: Icons.person_add_outlined,
                    texto: 'Añadir',
                    onTap: () {},
                    primaryColor: _primary,
                    surfaceContainerLow: _surfaceContainerLow,
                    onSurfaceVariant: _onSurfaceVariant,
                  ),
                  const SizedBox(width: 20),
                  AccionCircular(
                    icono: Icons.search,
                    texto: 'Buscar',
                    onTap: () {},
                    primaryColor: _primary,
                    surfaceContainerLow: _surfaceContainerLow,
                    onSurfaceVariant: _onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 32),
              OpcionLista(
                icono: Icons.notifications_none,
                texto: 'Notificaciones',
                onTap: () {},
                onSurfaceVariant: _onSurfaceVariant,
                onSurface: _onSurface,
              ),
              OpcionLista(
                icono: Icons.image_outlined,
                texto: 'Visibilidad de archivos multimedia',
                onTap: () {},
                onSurfaceVariant: _onSurfaceVariant,
                onSurface: _onSurface,
              ),
              OpcionLista(
                icono: Icons.lock_outline,
                texto: 'Cifrado',
                subtitulo:
                    'Los mensajes y las llamadas están cifrados de extremo a extremo.',
                onTap: () {},
                onSurfaceVariant: _onSurfaceVariant,
                onSurface: _onSurface,
              ),
              OpcionLista(
                icono: Icons.timer_outlined,
                texto: 'Mensajes temporales',
                subtitulo: 'Desactivados',
                onTap: () {},
                onSurfaceVariant: _onSurfaceVariant,
                onSurface: _onSurface,
              ),
              _buildOpcionConSwitch(
                icono: Icons.lock_person_outlined,
                texto: 'Restringir chat',
                subtitulo: 'Restringe y oculta este chat en este dispositivo.',
                valor: false,
                onChanged: (v) {},
              ),
              OpcionLista(
                icono: Icons.shield_outlined,
                texto: 'Privacidad avanzada del chat',
                subtitulo: 'Desactivada',
                onTap: () {},
                onSurfaceVariant: _onSurfaceVariant,
                onSurface: _onSurface,
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      Text(
                        'Participantes',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (!_cargandoParticipantes)
                        Text(
                          '${_participantes.length}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _primary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (_cargandoParticipantes)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: CircularProgressIndicator(color: _primary),
                  ),
                )
              else
                ..._participantes.map((p) => _buildParticipanteTile(p)),
              const SizedBox(height: 16),
              OpcionConIconoVerde(
                icono: Icons.group_add,
                texto: 'Añadir participantes',
                onTap: () {},
                verde: _verde,
                onSurface: _onSurface,
                onSurfaceVariant: _onSurfaceVariant,
              ),
              OpcionConIconoVerde(
                icono: Icons.exit_to_app,
                texto: 'Salir del grupo',
                onTap: () {},
                verde: _verde,
                onSurface: _onSurface,
                onSurfaceVariant: _onSurfaceVariant,
              ),
              const SizedBox(height: 16),
              OpcionDestructiva(
                icono: Icons.remove_circle_outline,
                texto: 'Vaciar chat',
                onTap: _vaciarChatGrupo,
                error: _error,
              ),
              OpcionDestructiva(
                icono: Icons.thumb_down_outlined,
                texto: 'Reportar grupo',
                onTap: () {},
                error: _error,
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    final fotoUrl = UrlHelper.completar(_fotoUrl ?? '');

    return Container(
      width: 120,
      height: 120,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _primary.withValues(alpha: 0.15),
      ),
      child: ClipOval(
        child: fotoUrl.isNotEmpty
            ? Image.network(
                fotoUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _avatarFallback(),
              )
            : _avatarFallback(),
      ),
    );
  }

  Widget _avatarFallback() {
    return Center(child: Icon(Icons.group, size: 56, color: _primary));
  }

  Widget _buildParticipanteTile(Map<String, dynamic> participante) {
    final nombre = participante['nombre'] ?? '';
    final apellido = participante['apellido'] ?? '';
    final username = participante['username'] ?? '';
    final fotoUrl = UrlHelper.completar(participante['foto_url'] ?? '');
    final esCreador = participante['esCreador'] == true;

    final nombreCompleto = '$nombre $apellido'.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _primary.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: ClipOval(
              child: fotoUrl.isNotEmpty
                  ? Image.network(
                      fotoUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          AvatarPersona(color: _primary),
                    )
                  : AvatarPersona(color: _primary),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        nombreCompleto.isEmpty ? 'Usuario' : nombreCompleto,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: _onSurface,
                        ),
                      ),
                    ),
                    if (esCreador) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Admin',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (username.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    '@$username',
                    style: TextStyle(fontSize: 13, color: _onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOpcionConSwitch({
    required IconData icono,
    required String texto,
    String? subtitulo,
    required bool valor,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Row(
        children: [
          Icon(icono, color: _onSurfaceVariant, size: 26),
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
                    color: _onSurface,
                  ),
                ),
                if (subtitulo != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitulo,
                    style: TextStyle(
                      fontSize: 13,
                      color: _onSurfaceVariant,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Switch(value: valor, onChanged: onChanged, activeColor: _primary),
        ],
      ),
    );
  }
}