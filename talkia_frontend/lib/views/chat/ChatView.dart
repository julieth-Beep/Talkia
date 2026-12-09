import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'audio_recorder_widget.dart';
import 'audio_player_bubble.dart';
import '../../viewmodels/chat_viewmodel.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../data/services/Contacto_Service.dart';
import 'DiccionarioView.dart';
import '../../data/services/VideoCall_Service.dart';
import '../../data/services/Chat_Service.dart';
import 'DetallesContactoView.dart';
import 'DetallesGrupoView.dart';
import '../../data/models/Conversacion_Model.dart';

class ChatView extends StatefulWidget {
  final String conversacionId;
  final String? otroUsuarioId;
  final String? otroUsuarioNombre;
  final String? titulo;
  final String? fotoUrl; // 👈 NUEVO
  final bool esGrupo;

  const ChatView({
    super.key,
    required this.conversacionId,
    this.otroUsuarioId,
    this.otroUsuarioNombre,
    this.titulo,
    this.fotoUrl, // 👈 NUEVO
    this.esGrupo = false,
  });

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final TextEditingController _mensajeController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _enviando = false;
  bool _conectandoLlamada = false;
  bool _grabandoAudio = false;
  int _cantidadMensajesAnterior = 0;

  String? _nombreMostrar;
  String? _fotoMostrar;

  // Datos del grupo (se actualizan si se editan desde Detalles)
  String? _tituloGrupo;
  String? _fotoGrupo;

  // Variable para el hover en Web
  String? _mensajeHoverId;

  // ─────────────── PALETA ───────────────
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _scaffoldBg =>
      _isDark ? const Color(0xFF121316) : const Color(0xFFF8F9FA);
  Color get _accent =>
      _isDark ? const Color(0xFFA5B4FC) : const Color(0xFF4F46E5);
  Color get _onSurface =>
      _isDark ? const Color(0xFFE6E1E9) : const Color(0xFF1A1A1C);
  Color get _onSurfaceVariant =>
      _isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
  Color get _videocam =>
      _isDark ? const Color(0xFF62CBD8) : const Color(0xFF006677);
  Color get _burbujaPropia => _isDark
      ? const Color.fromARGB(255, 67, 64, 107)
      : const Color.fromARGB(255, 101, 99, 151);
  Color get _burbujaAjena =>
      _isDark ? const Color(0xFF1B1D24) : const Color(0xFFFFFFFF);
  Color get _barraInferiorBg =>
      _isDark ? const Color(0xFF1B1D24) : const Color(0xFFFFFFFF);
  Color get _campoFill =>
      _isDark ? const Color(0xFF23252E) : Colors.grey.shade100;
  Color get _botonEnviar =>
      _isDark ? const Color(0xFFA5B4FC) : const Color.fromARGB(255, 46, 0, 119);

  @override
  void initState() {
    super.initState();
    _tituloGrupo = widget.titulo;
    _fotoGrupo = widget.fotoUrl;
    _mensajeController.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chatVM = context.read<ChatViewModel>();
      final userId = context.read<AuthViewModel>().usuario?.id;

      // 👇 CAMBIO: se pasa el userId para que el backend filtre los mensajes ocultos
      chatVM.iniciarEscuchaMensajes(widget.conversacionId, userId: userId);

      if (!widget.esGrupo && widget.otroUsuarioId != null) {
        _cargarDatosAMostrar();
      }
    });
  }

  String _completarUrl(String url) {
    if (url.isEmpty) return '';
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    if (url.startsWith('/')) {
      if (kIsWeb) return "http://localhost:3000$url";
      if (Platform.isAndroid) return "http://10.0.2.2:3000$url";
      return "http://localhost:3000$url";
    }
    return url;
  }

  Future<void> _cargarDatosAMostrar() async {
    final auth = context.read<AuthViewModel>();
    if (auth.usuario?.id == null || widget.otroUsuarioId == null) return;

    try {
      final resultado = await ContactoService.obtenerDatosAMostrar(
        duenoId: auth.usuario!.id!,
        contactoId: widget.otroUsuarioId!,
      );
      if (!mounted) return;
      setState(() {
        _nombreMostrar = (resultado['nombre'] ?? '').isNotEmpty
            ? resultado['nombre']
            : widget.otroUsuarioNombre;
        _fotoMostrar = resultado['foto'] ?? '';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _nombreMostrar = widget.otroUsuarioNombre;
      });
    }
  }

  @override
  void dispose() {
    final chatVM = context.read<ChatViewModel>();
    if (chatVM.mensajes.isEmpty && !widget.esGrupo) {
      ChatService.eliminarConversacionSiEstaVacia(widget.conversacionId);
    }
    chatVM.detenerEscuchaMensajes();
    _mensajeController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollAlFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _enviar() async {
    final texto = _mensajeController.text.trim();
    if (texto.isEmpty || _enviando) return;

    final auth = context.read<AuthViewModel>();
    final chatVM = context.read<ChatViewModel>();

    setState(() => _enviando = true);
    _mensajeController.clear();

    try {
      await chatVM.enviarMensaje(
        conversacionId: widget.conversacionId,
        remitenteId: auth.usuario!.id!,
        texto: texto,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Error al enviar: $e")));
      }
    }

    if (mounted) setState(() => _enviando = false);
    _scrollAlFinal();
  }

  void _enviarAudio(File archivo) async {
    final auth = context.read<AuthViewModel>();
    final chatVM = context.read<ChatViewModel>();
    await chatVM.enviarMensajeAudio(
      conversacionId: widget.conversacionId,
      remitenteId: auth.usuario!.id!,
      archivoAudio: archivo,
    );
    _scrollAlFinal();
  }

  void _enviarAudioBytes({
    required Uint8List bytes,
    required String nombreArchivo,
    File? archivoLocal,
  }) async {
    final auth = context.read<AuthViewModel>();
    final chatVM = context.read<ChatViewModel>();
    if (auth.usuario?.id == null) return;

    await chatVM.enviarMensajeAudioBytes(
      conversacionId: widget.conversacionId,
      remitenteId: auth.usuario!.id!,
      audioBytes: bytes,
      nombreArchivo: nombreArchivo,
    );
    _scrollAlFinal();
  }

  Future<void> _transcribirMensaje(dynamic mensaje) async {
    final auth = context.read<AuthViewModel>();
    final chatVM = context.read<ChatViewModel>();
    final userId = auth.usuario?.id;
    final mensajeId = mensaje.id;

    if (userId == null || mensajeId == null) return;

    await chatVM.transcribirAudio(
      mensajeId: mensajeId,
      userId: userId,
    );

    if (mounted && chatVM.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(chatVM.errorMessage!)),
      );
      chatVM.clearError();
    }
  }

  Future<void> _videollamada() async {
    if (_conectandoLlamada) return;
    final user = context.read<AuthViewModel>().usuario;
    if (user == null) return;
    setState(() => _conectandoLlamada = true);
    try {
      await VideoCallService.iniciarLlamada(
        conversacionId: widget.conversacionId,
        nombreUsuario: user.nombre,
        correoUsuario: user.correo,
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

  Widget _buildAvatarChat() {
    if (widget.esGrupo) {
      final fotoGrupoUrl = _completarUrl(_fotoGrupo ?? '');
      return Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: _accent.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: ClipOval(
          child: fotoGrupoUrl.isNotEmpty
              ? Image.network(
                  fotoGrupoUrl,
                  fit: BoxFit.cover,
                  width: 40,
                  height: 40,
                  errorBuilder: (_, __, ___) =>
                      Icon(Icons.group, color: _accent, size: 22),
                )
              : Icon(Icons.group, color: _accent, size: 22),
        ),
      );
    }

    final fotoUrl = _completarUrl(_fotoMostrar ?? '');

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: 0.1),
        shape: BoxShape.circle,
      ),
      child: ClipOval(
        child: fotoUrl.isNotEmpty
            ? Image.network(
                fotoUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _avatarInicial(),
              )
            : _avatarInicial(),
      ),
    );
  }

  Widget _avatarInicial() {
    final nombre = _nombreMostrar ?? widget.otroUsuarioNombre ?? 'U';
    return Container(
      color: _accent.withValues(alpha: 0.1),
      child: Center(
        child: Text(
          nombre.isNotEmpty ? nombre[0].toUpperCase() : '?',
          style: TextStyle(
            color: _accent,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  // Lógica para saber si puede editar (solo texto y < 5 mins)
  bool _puedeEditar(dynamic mensaje) {
    if (mensaje.tipo == 'audio') return false;
    final diferencia = DateTime.now().difference(mensaje.fecha);
    return diferencia.inMinutes < 5;
  }

  // Menú para Web (Flechita)
  Widget _buildMenuWeb(dynamic mensaje, bool esPropio) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.keyboard_arrow_down, size: 20, color: Colors.grey),
      tooltip: 'Opciones',
      onOpened: () {
        print('🟣 MENU SE ABRIO');
      },
      onSelected: (value) async {
        print('🟡 SE SELECCIONO: $value');
        if (value == 'transcribir') {
          await _transcribirMensaje(mensaje);
        } else if (value == 'eliminar') {
          _confirmarEliminar(mensaje);
        } else if (value == 'editar') {
          _abrirDialogoEditar(mensaje);
        } else if (value == 'responder') {
          // Lógica para responder
        } else if (value == 'reaccionar') {
          // Lógica para reaccionar
        }
      },
      itemBuilder: (BuildContext context) => [
        if (esPropio && _puedeEditar(mensaje))
          const PopupMenuItem(
            value: 'editar',
            child: Row(
              children: [
                Icon(Icons.edit_outlined, size: 20),
                SizedBox(width: 12),
                Text('Editar'),
              ],
            ),
          ),
        if (mensaje.tipo == 'audio')
          const PopupMenuItem(
            value: 'transcribir',
            child: Row(
              children: [
                Icon(Icons.translate, size: 20),
                SizedBox(width: 12),
                Text('Transcribir'),
              ],
            ),
          ),
        const PopupMenuItem(
          value: 'responder',
          child: Row(
            children: [
              Icon(Icons.reply, size: 20),
              SizedBox(width: 12),
              Text('Responder'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'reaccionar',
          child: Row(
            children: [
              Icon(Icons.emoji_emotions_outlined, size: 20),
              SizedBox(width: 12),
              Text('Reaccionar'),
            ],
          ),
        ),
        if (esPropio) ...[
          const PopupMenuDivider(),
          const PopupMenuItem(
            value: 'eliminar',
            child: Row(
              children: [
                Icon(Icons.delete_outline, color: Colors.red, size: 20),
                SizedBox(width: 12),
                Text('Eliminar', style: TextStyle(color: Colors.red)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // Menú para móvil (Al presionar unos segundos)
  void _mostrarMenuMovil(dynamic mensaje, bool esPropio) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (bottomSheetContext) {
        return SafeArea(
          child: Wrap(
            children: [
              if (esPropio && _puedeEditar(mensaje))
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Editar'),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    _abrirDialogoEditar(mensaje);
                  },
                ),
              if (mensaje.tipo == 'audio')
                ListTile(
                  leading: const Icon(Icons.translate),
                  title: const Text('Transcribir'),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    _transcribirMensaje(mensaje);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.reply),
                title: const Text('Responder'),
                onTap: () => Navigator.pop(bottomSheetContext),
              ),
              ListTile(
                leading: const Icon(Icons.emoji_emotions_outlined),
                title: const Text('Reaccionar'),
                onTap: () => Navigator.pop(bottomSheetContext),
              ),
              if (esPropio) ...[
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text(
                    'Eliminar',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    _confirmarEliminar(mensaje);
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  // 👈 DIÁLOGO DE ELIMINACIÓN CON LÓGICA DE 5 MINUTOS Y 3 BOTONES
  void _confirmarEliminar(dynamic mensaje) {
    print('🔴 SE LLAMO A ELIMINAR: ${mensaje.id}');
    final auth = context.read<AuthViewModel>();
    final usuarioId = auth.usuario?.id ?? "usuario_desconocido";
    final mensajeId = mensaje.id ?? "id_invalido";

    DateTime fechaMensaje;
    final f = mensaje.fecha;
    if (f is DateTime) {
      fechaMensaje = f;
    } else if (f != null && f.toDate != null) {
      fechaMensaje = f.toDate();
    } else {
      fechaMensaje = DateTime.now();
    }

    final diferencia = DateTime.now().difference(fechaMensaje);
    final puedeEliminarParaTodos = diferencia.inMinutes < 5;

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('¿Quieres eliminar este mensaje?'),
        content: const SizedBox.shrink(),
        actionsAlignment: MainAxisAlignment.end,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            style: TextButton.styleFrom(foregroundColor: Colors.grey.shade700),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              final chatVM = context.read<ChatViewModel>();
              final exito = await chatVM.eliminarMensaje(
                mensajeId,
                usuarioId,
                false,
              );
              if (!exito && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Error al eliminar el mensaje')),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: const Text('Eliminar para mí'),
          ),
          if (puedeEliminarParaTodos) ...[
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                final chatVM = context.read<ChatViewModel>();
                final exito = await chatVM.eliminarMensaje(
                  mensajeId,
                  usuarioId,
                  true,
                );
                if (!exito && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Error al eliminar para todos'),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: const Text('Eliminar para todos'),
            ),
          ],
        ],
      ),
    );
  }

  void _abrirDialogoEditar(dynamic mensaje) {
    final controller = TextEditingController(text: mensaje.textoOriginal ?? '');
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Editar mensaje'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Nuevo texto...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Lógica de edición pendiente')),
              );
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    print('🟢 CHATVIEW BUILD EJECUTANDO');
    final chatVM = context.watch<ChatViewModel>();
    final auth = context.watch<AuthViewModel>();
    final usuario = auth.usuario;

    if (chatVM.mensajes.length != _cantidadMensajesAnterior) {
      _cantidadMensajesAnterior = chatVM.mensajes.length;
      _scrollAlFinal();
    }

    final tituloChat = widget.esGrupo
        ? (_tituloGrupo ?? "Grupo")
        : (_nombreMostrar ?? widget.otroUsuarioNombre ?? "Chat");

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: _scaffoldBg.withValues(alpha: 0.8),
        elevation: 0,
        foregroundColor: _onSurface,
        centerTitle: false,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: _onSurface),
          onPressed: () => Navigator.pop(context),
        ),
        title: InkWell(
          onTap: _abrirDetalles,
          child: Row(
            children: [
              _buildAvatarChat(),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tituloChat,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _onSurface,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            onPressed: _conectandoLlamada ? null : _videollamada,
            tooltip: widget.esGrupo ? "Videollamada grupal" : "Videollamada",
            icon: _conectandoLlamada
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(Icons.videocam_outlined, color: _videocam),
          ),
          if (!widget.esGrupo)
            Container(
              margin: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                color: _accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(999),
              ),
              child: IconButton(
                icon: Icon(Icons.menu_book_outlined, size: 20, color: _accent),
                tooltip: 'Diccionario personalizado',
                onPressed: () {
                  if (widget.otroUsuarioId == null) return;
                  final auth = context.read<AuthViewModel>();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DiccionarioView(
                        usuarioId: auth.usuario!.id!,
                        contactoId: widget.otroUsuarioId!,
                        contactoNombre: tituloChat,
                      ),
                    ),
                  );
                },
              ),
            )
          else
            const SizedBox(width: 16),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: chatVM.mensajes.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 64,
                          color: _onSurfaceVariant.withValues(alpha: 0.3),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          "No hay mensajes aún",
                          style: TextStyle(
                            fontSize: 16,
                            color: _onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "Envía un mensaje para empezar",
                          style: TextStyle(
                            fontSize: 14,
                            color: _onSurfaceVariant.withValues(alpha: 0.6),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: chatVM.mensajes.length,
                    itemBuilder: (context, index) {
                      final mensaje = chatVM.mensajes[index];
                      final esPropio =
                          usuario != null &&
                          chatVM.esMensajePropio(mensaje, usuario.id!);
                      final texto = usuario != null
                          ? chatVM.obtenerTextoTraducido(
                              mensaje,
                              usuario.idiomaPredeterminado,
                            )
                          : (mensaje.textoOriginal ?? "");

                      return MouseRegion(
                        onEnter: (_) {
                          if (kIsWeb)
                            setState(() => _mensajeHoverId = mensaje.id);
                        },
                        onExit: (_) {
                          if (kIsWeb) setState(() => _mensajeHoverId = null);
                        },
                        child: GestureDetector(
                          onLongPress: () {
                            if (!kIsWeb) {
                              _mostrarMenuMovil(mensaje, esPropio);
                            }
                          },
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: Align(
                                  alignment: esPropio
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    constraints: BoxConstraints(
                                      maxWidth:
                                          MediaQuery.of(context).size.width *
                                          0.75,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: esPropio
                                          ? _burbujaPropia
                                          : _burbujaAjena,
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.05,
                                          ),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: mensaje.tipo == "audio"
                                        ? Builder(
                                            builder: (context) {
                                              final transcribiendo =
                                                  chatVM.estaTranscribiendo(
                                                    mensaje.id,
                                                  );
                                              final original =
                                                  (mensaje.textoOriginal ?? '')
                                                      .trim();
                                              final traducido = texto.trim();
                                              final tieneTexto =
                                                  original.isNotEmpty ||
                                                  traducido.isNotEmpty;

                                              final textoPrincipal = !esPropio &&
                                                      traducido.isNotEmpty
                                                  ? traducido
                                                  : original;
                                              final mostrarSecundario =
                                                  !esPropio &&
                                                  original.isNotEmpty &&
                                                  traducido.isNotEmpty &&
                                                  traducido != original;

                                              final colorTexto = esPropio
                                                  ? Colors.white
                                                  : _onSurface;
                                              final colorSecundario = esPropio
                                                  ? Colors.white.withValues(
                                                      alpha: 0.75,
                                                    )
                                                  : _onSurfaceVariant;

                                              return Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  if (widget.esGrupo &&
                                                      !esPropio &&
                                                      mensaje.remitenteNombre !=
                                                          null)
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                            bottom: 4,
                                                          ),
                                                      child: Text(
                                                        mensaje.remitenteNombre!,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: _accent,
                                                        ),
                                                      ),
                                                    ),
                                                  AudioPlayerBubble(
                                                    audioUrl: mensaje.audioUrl!,
                                                    esPropio: esPropio,
                                                  ),
                                                  if (transcribiendo)
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                            top: 6,
                                                            left: 8,
                                                          ),
                                                      child: Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          SizedBox(
                                                            width: 14,
                                                            height: 14,
                                                            child:
                                                                CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                              valueColor:
                                                                  AlwaysStoppedAnimation<
                                                                    Color
                                                                  >(colorTexto),
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          Text(
                                                            "Transcribiendo...",
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                              color:
                                                                  colorSecundario,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    )
                                                  else if (tieneTexto) ...[
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            vertical: 6,
                                                          ),
                                                      child: Container(
                                                        height: 1,
                                                        color: colorSecundario
                                                            .withValues(
                                                              alpha: 0.25,
                                                            ),
                                                      ),
                                                    ),
                                                    if (textoPrincipal.isNotEmpty)
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 8,
                                                            ),
                                                        child: Text(
                                                          textoPrincipal,
                                                          style: TextStyle(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            height: 1.35,
                                                            color: colorTexto,
                                                          ),
                                                        ),
                                                      ),
                                                    if (mostrarSecundario)
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              top: 4,
                                                              left: 8,
                                                              right: 8,
                                                            ),
                                                        child: Text(
                                                          original,
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            fontStyle:
                                                                FontStyle.italic,
                                                            height: 1.3,
                                                            color:
                                                                colorSecundario,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ],
                                              );
                                            },
                                          )
                                        : IntrinsicWidth(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (widget.esGrupo &&
                                                    !esPropio &&
                                                    mensaje.remitenteNombre !=
                                                        null)
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          bottom: 4,
                                                        ),
                                                    child: Text(
                                                      mensaje.remitenteNombre!,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: _accent,
                                                      ),
                                                    ),
                                                  ),
                                                if (esPropio)
                                                  Text(
                                                    mensaje.textoOriginal ?? '',
                                                    style: const TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      height: 1.4,
                                                      color: Colors.white,
                                                    ),
                                                  )
                                                else ...[
                                                  Text(
                                                    mensaje.textoOriginal ?? '',
                                                    style: TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      height: 1.4,
                                                      color: _onSurfaceVariant,
                                                    ),
                                                  ),
                                                  if (texto.isNotEmpty &&
                                                      texto !=
                                                          mensaje.textoOriginal)
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            vertical: 8,
                                                          ),
                                                      child: Container(
                                                        height: 1,
                                                        color: _onSurfaceVariant
                                                            .withValues(
                                                              alpha: 0.20,
                                                            ),
                                                      ),
                                                    ),
                                                  if (texto.isNotEmpty &&
                                                      texto !=
                                                          mensaje.textoOriginal)
                                                    Text(
                                                      texto,
                                                      style: TextStyle(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        height: 1.4,
                                                        color: _onSurface,
                                                      ),
                                                    ),
                                                ],
                                              ],
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                              if (kIsWeb)
                                Positioned(
                                  top: -8,
                                  right: esPropio ? -12 : null,
                                  left: !esPropio ? -12 : null,
                                  child: IgnorePointer(
                                    ignoring: _mensajeHoverId != mensaje.id,
                                    child: AnimatedOpacity(
                                      opacity: _mensajeHoverId == mensaje.id
                                          ? 1.0
                                          : 0.0,
                                      duration: const Duration(
                                        milliseconds: 100,
                                      ),
                                      child: _buildMenuWeb(mensaje, esPropio),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _barraInferiorBg,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Row(
              children: [
                if (!_grabandoAudio) ...[
                  Expanded(
                    child: TextField(
                      controller: _mensajeController,
                      style: TextStyle(color: _onSurface),
                      cursorColor: _accent,
                      decoration: InputDecoration(
                        hintText: "Escribe un mensaje...",
                        hintStyle: TextStyle(color: _onSurfaceVariant),
                        filled: true,
                        fillColor: _campoFill,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onSubmitted: (_) => _enviar(),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (_mensajeController.text.trim().isEmpty)
                  Flexible(
                    flex: _grabandoAudio ? 1 : 0,
                    fit: _grabandoAudio ? FlexFit.tight : FlexFit.loose,
                    child: AudioRecorderButton(
                      key: const ValueKey('audio_recorder_unico'),
                      accentColor: _botonEnviar,
                      onGrabandoChanged: (grabando) {
                        if (mounted) {
                          setState(() => _grabandoAudio = grabando);
                        }
                      },
                      onAudioListo: _enviarAudio,
                      onAudioBytesListo: _enviarAudioBytes,
                    ),
                  )
                else
                  SizedBox(
                    width: 46,
                    height: 46,
                    child: Material(
                      color: _botonEnviar,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _enviando ? null : _enviar,
                        child: const Icon(
                          Icons.send,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _abrirDetalles() async {
    if (widget.esGrupo) {
      final actualizado = await Navigator.push<ConversacionModel>(
        context,
        MaterialPageRoute(
          builder: (context) => DetallesGrupoView(
            nombre: _tituloGrupo ?? "Grupo",
            fotoUrl: _fotoGrupo,
            conversacionId: widget.conversacionId,
          ),
        ),
      );
      if (actualizado != null && mounted) {
        setState(() {
          _tituloGrupo = actualizado.nombre ?? _tituloGrupo;
          _fotoGrupo = actualizado.fotoUrl ?? _fotoGrupo;
        });
      }
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => DetallesContactoView(
            nombre:
                _nombreMostrar ??
                widget.otroUsuarioNombre ??
                widget.titulo ??
                'Usuario',
            username: null,
            telefono: null,
            fotoUrl: _fotoMostrar,
            esGrupo: false,
            cantidadMiembros: null,
            conversacionId: widget.conversacionId,
            otroUsuarioId: widget.otroUsuarioId,
          ),
        ),
      );
    }
  }
}