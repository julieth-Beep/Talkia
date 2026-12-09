import 'dart:async';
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
import '../llamadas/SubtitulosLlamadaView.dart';
import '../../data/services/Chat_Service.dart';
import '../../data/services/Usuario_Service.dart';
import 'DetallesContactoView.dart';
import 'DetallesGrupoView.dart';
import '../../data/models/Conversacion_Model.dart';

class ChatView extends StatefulWidget {
  final String conversacionId;
  final String? otroUsuarioId;
  final String? otroUsuarioNombre;
  final String? titulo;
  final String? fotoUrl;
  final bool esGrupo;

  const ChatView({
    super.key,
    required this.conversacionId,
    this.otroUsuarioId,
    this.otroUsuarioNombre,
    this.titulo,
    this.fotoUrl,
    this.esGrupo = false,
  });

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView>
    with WidgetsBindingObserver {

  final TextEditingController _mensajeController =
      TextEditingController();

  final ScrollController _scrollController =
      ScrollController();

  late ChatViewModel _chatVM;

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

  // ==========================================
  // SISTEMA DE PRESENCIA
  // ==========================================

  Timer? _timerPresencia;

  bool _enLinea = false;
  bool _presenciaDisponible = false;
  bool _consultandoPresencia = false;
  bool _marcandoLeidos = false;
  bool _appActiva = true;

  String? _ultimaConexion;

  // ==========================================
  // PALETA ORIGINAL DE TALKIA 3
  // ==========================================

  bool get _isDark =>
      Theme.of(context).brightness == Brightness.dark;

  Color get _scaffoldBg =>
      _isDark
          ? const Color(0xFF121316)
          : const Color(0xFFF8F9FA);

  Color get _accent =>
      _isDark
          ? const Color(0xFFA5B4FC)
          : const Color(0xFF4F46E5);

  Color get _onSurface =>
      _isDark
          ? const Color(0xFFE6E1E9)
          : const Color(0xFF1A1A1C);

  Color get _onSurfaceVariant =>
      _isDark
          ? const Color(0xFFA1A1AA)
          : const Color(0xFF52525B);

  Color get _videocam =>
      _isDark
          ? const Color(0xFF62CBD8)
          : const Color(0xFF006677);

  Color get _burbujaPropia =>
      _isDark
          ? const Color.fromARGB(255, 67, 64, 107)
          : const Color.fromARGB(255, 101, 99, 151);

  Color get _burbujaAjena =>
      _isDark
          ? const Color(0xFF1B1D24)
          : const Color(0xFFFFFFFF);

  Color get _barraInferiorBg =>
      _isDark
          ? const Color(0xFF1B1D24)
          : const Color(0xFFFFFFFF);

  Color get _campoFill =>
      _isDark
          ? const Color(0xFF23252E)
          : Colors.grey.shade100;

  Color get _botonEnviar =>
      _isDark
          ? const Color(0xFFA5B4FC)
          : const Color.fromARGB(255, 46, 0, 119);

  Color get _colorEnLinea =>
      _isDark
          ? const Color(0xFF4ADE80)
          : const Color(0xFF16A34A);

  // ==========================================
  // INICIALIZACIÓN DEL CHAT
  // ==========================================

  @override
  void initState() {
    super.initState();

    _tituloGrupo = widget.titulo;
    _fotoGrupo = widget.fotoUrl;

    WidgetsBinding.instance.addObserver(this);

    final estado = WidgetsBinding.instance.lifecycleState;

    _appActiva = estado == null ||
        estado == AppLifecycleState.resumed;

    _chatVM = context.read<ChatViewModel>();

    _mensajeController.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });

    _chatVM.addListener(_alActualizarMensajes);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _chatVM.iniciarEscuchaMensajes(
        widget.conversacionId,
      );

      unawaited(_marcarMensajesLeidos());

      if (!widget.esGrupo &&
          widget.otroUsuarioId != null) {

        unawaited(_cargarDatosAMostrar());

        _iniciarConsultaPresencia();
      }
    });
  }

  // ==========================================
  // CICLO DE VIDA DE LA APLICACIÓN
  // ==========================================

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    if (!mounted) return;

    if (state == AppLifecycleState.resumed) {
      _appActiva = true;

      _iniciarConsultaPresencia();

      unawaited(_marcarMensajesLeidos());

    } else if (
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {

      _appActiva = false;

      _timerPresencia?.cancel();
      _timerPresencia = null;
    }
  }

  // ==========================================
  // CONSULTAR ESTADO DEL CONTACTO
  // ==========================================

  void _iniciarConsultaPresencia() {
    _timerPresencia?.cancel();

    if (widget.esGrupo ||
        widget.otroUsuarioId == null ||
        !_appActiva) {
      return;
    }

    unawaited(_consultarPresencia());

    _timerPresencia = Timer.periodic(
      const Duration(seconds: 15),
      (_) {
        if (mounted && _appActiva) {
          unawaited(_consultarPresencia());
        }
      },
    );
  }

  Future<void> _consultarPresencia() async {
    if (!mounted ||
        widget.esGrupo ||
        widget.otroUsuarioId == null ||
        _consultandoPresencia ||
        !_appActiva) {
      return;
    }

    _consultandoPresencia = true;

    try {
      final datos =
          await UsuarioService.obtenerPresencia(
        usuarioId: widget.otroUsuarioId!,
      );

      if (!mounted) return;

      setState(() {
        _enLinea = datos['enLinea'] == true;

        _ultimaConexion =
            datos['ultimaConexion']?.toString();

        _presenciaDisponible = true;
      });

    } catch (e) {
      if (!mounted) return;

      setState(() {
        _presenciaDisponible = false;
        _enLinea = false;
      });

      debugPrint(
        "Error consultando presencia: $e",
      );

    } finally {
      _consultandoPresencia = false;
    }
  }

  String get _textoPresencia {
    if (!_presenciaDisponible) {
      return "Estado no disponible";
    }

    return UsuarioService.formatearPresencia(
      enLinea: _enLinea,
      ultimaConexion: _ultimaConexion,
    );
  }

  // ==========================================
  // MENSAJES LEÍDOS
  // ==========================================

  void _alActualizarMensajes() {
    if (!mounted || !_appActiva) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_appActiva) return;

      unawaited(_marcarMensajesLeidos());
    });
  }

  Future<void> _marcarMensajesLeidos() async {
    if (!mounted ||
        !_appActiva ||
        _marcandoLeidos) {
      return;
    }

    if (ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final uid =
        context.read<AuthViewModel>().usuario?.id;

    if (uid == null) return;

    final hayNoLeidos = _chatVM.mensajes.any(
      (mensaje) =>
          mensaje.conversacionId ==
              widget.conversacionId &&
          mensaje.remitenteId != uid &&
          !mensaje.leido,
    );

    if (!hayNoLeidos) return;

    _marcandoLeidos = true;

    try {
      await _chatVM.marcarComoLeidos(
        conversacionId: widget.conversacionId,
        userId: uid,
      );

    } catch (e) {
      debugPrint(
        "Error marcando mensajes como leídos: $e",
      );

    } finally {
      _marcandoLeidos = false;
    }
  }

  // ==========================================
  // FORMATO DE HORA
  // ==========================================

  String _formatoHora(DateTime fecha) {
    final local = fecha.toLocal();

    final hora = local.hour % 12 == 0
        ? 12
        : local.hour % 12;

    final minuto = local.minute
        .toString()
        .padLeft(2, '0');

    final periodo =
        local.hour >= 12 ? 'p. m.' : 'a. m.';

    return '$hora:$minuto $periodo';
  }

  String _formatoFecha(DateTime fecha) {
    final local = fecha.toLocal();
    final ahora = DateTime.now();

    final hoy = DateTime(
      ahora.year,
      ahora.month,
      ahora.day,
    );

    final diaMensaje = DateTime(
      local.year,
      local.month,
      local.day,
    );

    final ayer = DateTime(
      ahora.year,
      ahora.month,
      ahora.day - 1,
    );

    if (diaMensaje == hoy) {
      return "Hoy";
    }

    if (diaMensaje == ayer) {
      return "Ayer";
    }

    const meses = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];

    if (local.year == ahora.year) {
      return '${local.day} de ${meses[local.month - 1]}';
    }

    return '${local.day} de '
        '${meses[local.month - 1]} '
        'de ${local.year}';
  }

  bool _mismoDia(DateTime a, DateTime b) {
    final primera = a.toLocal();
    final segunda = b.toLocal();

    return primera.year == segunda.year &&
        primera.month == segunda.month &&
        primera.day == segunda.day;
  }

  // ==========================================
  // SEPARADOR DE FECHAS
  // ==========================================

  Widget _separadorFecha(DateTime fecha) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(
          vertical: 14,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: _accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          _formatoFecha(fecha),
          style: TextStyle(
            color: _onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // HORA Y CONFIRMACIÓN DE LECTURA
  // ==========================================

  Widget _estadoMensaje(
    dynamic mensaje,
    bool esPropio,
  ) {
    final leido =
        mensaje.leido == true && !widget.esGrupo;

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            _formatoHora(mensaje.fecha),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w400,
              color: esPropio
                  ? Colors.white70
                  : _onSurfaceVariant,
            ),
          ),

          if (esPropio) ...[
            const SizedBox(width: 5),

            Tooltip(
              message: leido ? 'Leído' : 'Enviado',
              child: Icon(
                leido
                    ? Icons.done_all
                    : Icons.done,
                size: 16,
                color: leido
                    ? const Color(0xFF93C5FD)
                    : Colors.white70,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // COMPLETAR URL DE ARCHIVOS
  // ==========================================

  String _completarUrl(String url) {
    if (url.isEmpty) return '';

    if (url.startsWith('http://') ||
        url.startsWith('https://')) {
      return url;
    }

    if (url.startsWith('/')) {
      if (kIsWeb) {
        return "http://localhost:3000$url";
      }

      if (Platform.isAndroid) {
        return "http://127.0.0.1:3000$url";
      }

      return "http://localhost:3000$url";
    }

    return url;
  }

  // ==========================================
  // DATOS DEL CONTACTO
  // ==========================================

  Future<void> _cargarDatosAMostrar() async {
    final auth = context.read<AuthViewModel>();

    if (auth.usuario?.id == null ||
        widget.otroUsuarioId == null) {
      return;
    }

    try {
      final resultado =
          await ContactoService.obtenerDatosAMostrar(
        duenoId: auth.usuario!.id!,
        contactoId: widget.otroUsuarioId!,
      );

      if (!mounted) return;

      setState(() {
        _nombreMostrar =
            (resultado['nombre'] ?? '').isNotEmpty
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

  // ==========================================
  // LIBERAR RECURSOS
  // ==========================================

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _timerPresencia?.cancel();
    _timerPresencia = null;

    _chatVM.removeListener(_alActualizarMensajes);

    _chatVM.detenerEscuchaMensajes();

    _mensajeController.dispose();
    _scrollController.dispose();

    super.dispose();
  }

  // ==========================================
  // DESPLAZAMIENTO AL ÚLTIMO MENSAJE
  // ==========================================

  void _scrollAlFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(
            milliseconds: 250,
          ),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ==========================================
  // ENVIAR MENSAJE DE TEXTO
  // ==========================================

  Future<void> _enviar() async {
    final texto = _mensajeController.text.trim();

    if (texto.isEmpty || _enviando) return;

    final auth = context.read<AuthViewModel>();
    final usuarioId = auth.usuario?.id;

    if (usuarioId == null) return;

    setState(() {
      _enviando = true;
    });

    _mensajeController.clear();

    try {
      final enviado = await _chatVM.enviarMensaje(
        conversacionId: widget.conversacionId,
        remitenteId: usuarioId,
        texto: texto,
      );

      if (!mounted) return;

      if (!enviado) {
        if (_mensajeController.text.isEmpty) {
          _mensajeController.text = texto;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _chatVM.errorMessage ??
                  "No se pudo enviar el mensaje.",
            ),
          ),
        );

        _chatVM.clearError();
      } else {
        _scrollAlFinal();
      }

    } catch (e) {
      if (!mounted) return;

      if (_mensajeController.text.isEmpty) {
        _mensajeController.text = texto;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error al enviar: $e"),
        ),
      );

    } finally {
      if (mounted) {
        setState(() {
          _enviando = false;
        });
      }
    }
  }

  // ==========================================
  // ENVIAR AUDIO EN MÓVIL
  // ==========================================

  void _enviarAudio(File archivo) async {
    final auth = context.read<AuthViewModel>();
    final usuarioId = auth.usuario?.id;

    if (usuarioId == null) return;

    try {
      final enviado =
          await _chatVM.enviarMensajeAudio(
        conversacionId: widget.conversacionId,
        remitenteId: usuarioId,
        archivoAudio: archivo,
      );

      if (!mounted) return;

      if (!enviado) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _chatVM.errorMessage ??
                  "No se pudo enviar el audio.",
            ),
          ),
        );

        _chatVM.clearError();
      } else {
        _scrollAlFinal();
      }

    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error enviando audio: $e"),
        ),
      );
    }
  }

  // ==========================================
  // ENVIAR AUDIO EN WEB
  // ==========================================

  void _enviarAudioBytes({
    required Uint8List bytes,
    required String nombreArchivo,
    File? archivoLocal,
  }) async {
    final auth = context.read<AuthViewModel>();
    final usuarioId = auth.usuario?.id;

    if (usuarioId == null) return;

    try {
      final enviado =
          await _chatVM.enviarMensajeAudioBytes(
        conversacionId: widget.conversacionId,
        remitenteId: usuarioId,
        audioBytes: bytes,
        nombreArchivo: nombreArchivo,
      );

      if (!mounted) return;

      if (!enviado) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _chatVM.errorMessage ??
                  "No se pudo enviar el audio.",
            ),
          ),
        );

        _chatVM.clearError();
      } else {
        _scrollAlFinal();
      }

    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error enviando audio: $e"),
        ),
      );
    }
  }

  // ==========================================
  // TRANSCRIBIR Y TRADUCIR AUDIO
  // ==========================================

  Future<void> _transcribirMensaje(
    dynamic mensaje,
  ) async {
    final auth = context.read<AuthViewModel>();

    final userId = auth.usuario?.id;
    final mensajeId = mensaje.id;

    if (userId == null || mensajeId == null) {
      return;
    }

    await _chatVM.transcribirAudio(
      mensajeId: mensajeId,
      userId: userId,
    );

    if (mounted && _chatVM.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_chatVM.errorMessage!),
        ),
      );

      _chatVM.clearError();
    }
  }

  // ==========================================
  // VIDEOLLAMADAS
  // ==========================================

  Future<void> _videollamada() async {
    if (_conectandoLlamada) return;

    final user =
        context.read<AuthViewModel>().usuario;

    if (user == null) return;

    setState(() {
      _conectandoLlamada = true;
    });

    try {
      try {
        await UsuarioService.notificarLlamada(
          conversacionId: widget.conversacionId,
        );

      } catch (e) {
        debugPrint(
          "Aviso de llamada no enviado: $e",
        );
      }

      if (!mounted) return;

      final nombreLlamada =
          (widget.titulo?.trim().isNotEmpty ?? false)
              ? widget.titulo!.trim()
              : (_nombreMostrar ??
                  widget.otroUsuarioNombre ??
                  'Contacto');

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SubtitulosLlamadaView(
            conversacionId: widget.conversacionId,
            otroUsuarioNombre: nombreLlamada,
            esGrupo: widget.esGrupo,
          ),
        ),
      );

      if (mounted) {
        unawaited(_marcarMensajesLeidos());
      }

    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "No se pudo iniciar la videollamada: $e",
          ),
        ),
      );

    } finally {
      if (mounted) {
        setState(() {
          _conectandoLlamada = false;
        });
      }
    }
  }

  // ==========================================
  // AVATAR DEL CHAT
  // ==========================================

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

    final fotoUrl = _completarUrl(
      _fotoMostrar ?? '',
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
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
                    errorBuilder: (_, __, ___) =>
                        _avatarInicial(),
                  )
                : _avatarInicial(),
          ),
        ),

        // Indicador verde de conexión.
        if (_enLinea && _presenciaDisponible)
          Positioned(
            bottom: -1,
            right: -1,
            child: Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                color: _colorEnLinea,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _scaffoldBg,
                  width: 2.5,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _avatarInicial() {
    final nombre =
        _nombreMostrar ??
        widget.otroUsuarioNombre ??
        'U';

    return Container(
      color: _accent.withValues(alpha: 0.1),
      child: Center(
        child: Text(
          nombre.isNotEmpty
              ? nombre[0].toUpperCase()
              : '?',
          style: TextStyle(
            color: _accent,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // VALIDAR TIEMPO DE EDICIÓN
  // ==========================================

  bool _puedeEditar(dynamic mensaje) {
    if (mensaje.tipo == 'audio') return false;

    final diferencia =
        DateTime.now().difference(mensaje.fecha);

    return !diferencia.isNegative &&
        diferencia.inSeconds < 300;
  }

  // ==========================================
  // MENÚ DE MENSAJES PARA WEB
  // ==========================================

  Widget _buildMenuWeb(
    dynamic mensaje,
    bool esPropio,
  ) {
    return PopupMenuButton<String>(
      icon: const Icon(
        Icons.keyboard_arrow_down,
        size: 20,
        color: Colors.grey,
      ),
      tooltip: 'Opciones del mensaje',

      onSelected: (value) async {
        switch (value) {
          case 'transcribir':
            await _transcribirMensaje(mensaje);
            break;

          case 'eliminar':
            _confirmarEliminar(mensaje);
            break;

          case 'editar':
            _abrirDialogoEditar(mensaje);
            break;

          case 'responder':
            _mostrarFuncionPendiente('Responder');
            break;

          case 'reaccionar':
            _mostrarFuncionPendiente('Reaccionar');
            break;
        }
      },

      itemBuilder: (BuildContext context) => [
        if (esPropio && _puedeEditar(mensaje))
          const PopupMenuItem(
            value: 'editar',
            child: Row(
              children: [
                Icon(
                  Icons.edit_outlined,
                  size: 20,
                ),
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
                Icon(
                  Icons.translate,
                  size: 20,
                ),
                SizedBox(width: 12),
                Text('Transcribir'),
              ],
            ),
          ),

        const PopupMenuItem(
          value: 'responder',
          child: Row(
            children: [
              Icon(
                Icons.reply,
                size: 20,
              ),
              SizedBox(width: 12),
              Text('Responder'),
            ],
          ),
        ),

        const PopupMenuItem(
          value: 'reaccionar',
          child: Row(
            children: [
              Icon(
                Icons.emoji_emotions_outlined,
                size: 20,
              ),
              SizedBox(width: 12),
              Text('Reaccionar'),
            ],
          ),
        ),

        const PopupMenuDivider(),

        const PopupMenuItem(
          value: 'eliminar',
          child: Row(
            children: [
              Icon(
                Icons.delete_outline,
                color: Colors.red,
                size: 20,
              ),
              SizedBox(width: 12),
              Text(
                'Eliminar',
                style: TextStyle(
                  color: Colors.red,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // MENÚ DE MENSAJES PARA MÓVIL
  // ==========================================

  void _mostrarMenuMovil(
    dynamic mensaje,
    bool esPropio,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _barraInferiorBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(20),
        ),
      ),

      builder: (bottomSheetContext) {
        return SafeArea(
          child: Wrap(
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(
                    top: 10,
                    bottom: 12,
                  ),
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _onSurfaceVariant
                        .withValues(alpha: 0.3),
                    borderRadius:
                        BorderRadius.circular(10),
                  ),
                ),
              ),

              if (esPropio && _puedeEditar(mensaje))
                ListTile(
                  leading: Icon(
                    Icons.edit_outlined,
                    color: _onSurface,
                  ),
                  title: Text(
                    'Editar',
                    style: TextStyle(
                      color: _onSurface,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);

                    _abrirDialogoEditar(mensaje);
                  },
                ),

              if (mensaje.tipo == 'audio')
                ListTile(
                  leading: Icon(
                    Icons.translate,
                    color: _accent,
                  ),
                  title: Text(
                    'Transcribir',
                    style: TextStyle(
                      color: _onSurface,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);

                    _transcribirMensaje(mensaje);
                  },
                ),

              ListTile(
                leading: Icon(
                  Icons.reply,
                  color: _onSurface,
                ),
                title: Text(
                  'Responder',
                  style: TextStyle(
                    color: _onSurface,
                  ),
                ),
                onTap: () {
                  Navigator.pop(bottomSheetContext);

                  _mostrarFuncionPendiente(
                    'Responder',
                  );
                },
              ),

              ListTile(
                leading: Icon(
                  Icons.emoji_emotions_outlined,
                  color: _onSurface,
                ),
                title: Text(
                  'Reaccionar',
                  style: TextStyle(
                    color: _onSurface,
                  ),
                ),
                onTap: () {
                  Navigator.pop(bottomSheetContext);

                  _mostrarFuncionPendiente(
                    'Reaccionar',
                  );
                },
              ),

              const Divider(),

              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: Colors.red,
                ),
                title: const Text(
                  'Eliminar',
                  style: TextStyle(
                    color: Colors.red,
                  ),
                ),
                onTap: () {
                  Navigator.pop(bottomSheetContext);

                  _confirmarEliminar(mensaje);
                },
              ),

              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // AVISO DE FUNCIONES PENDIENTES
  // ==========================================

  void _mostrarFuncionPendiente(String funcion) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$funcion todavía no está disponible.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ==========================================
  // ELIMINAR MENSAJES
  // ==========================================

  void _confirmarEliminar(dynamic mensaje) {
    final auth = context.read<AuthViewModel>();

    final usuarioId = auth.usuario?.id;
    final mensajeId = mensaje.id;

    if (usuarioId == null || mensajeId == null) {
      return;
    }

    final DateTime fechaMensaje = mensaje.fecha;

    final diferencia =
        DateTime.now().difference(fechaMensaje);

    final esPropio =
        mensaje.remitenteId == usuarioId;

    final puedeEliminarParaTodos =
        esPropio &&
        !diferencia.isNegative &&
        diferencia.inSeconds < 300;

    showDialog(
      context: context,
      useRootNavigator: true,

      builder: (dialogContext) => AlertDialog(
        backgroundColor: _barraInferiorBg,

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),

        title: Text(
          '¿Quieres eliminar este mensaje?',
          style: TextStyle(
            color: _onSurface,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),

        content: Text(
          puedeEliminarParaTodos
              ? 'Puedes eliminarlo solo para ti '
                  'o para todos los participantes.'
              : 'El mensaje se eliminará '
                  'de tu conversación.',
          style: TextStyle(
            color: _onSurfaceVariant,
          ),
        ),

        actionsAlignment: MainAxisAlignment.end,

        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            style: TextButton.styleFrom(
              foregroundColor: _onSurfaceVariant,
            ),
            child: const Text('Cancelar'),
          ),

          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);

              await _eliminarMensaje(
                mensajeId,
                usuarioId,
                false,
              );
            },

            style: ElevatedButton.styleFrom(
              backgroundColor:
                  const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.circular(20),
              ),
            ),

            child: const Text(
              'Eliminar para mí',
            ),
          ),

          if (puedeEliminarParaTodos)
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dialogContext);

                await _eliminarMensaje(
                  mensajeId,
                  usuarioId,
                  true,
                );
              },

              style: ElevatedButton.styleFrom(
                backgroundColor:
                    Colors.red.shade700,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(20),
                ),
              ),

              child: const Text(
                'Eliminar para todos',
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _eliminarMensaje(
    String mensajeId,
    String usuarioId,
    bool paraTodos,
  ) async {
    try {
      final exito = await _chatVM.eliminarMensaje(
        mensajeId,
        usuarioId,
        paraTodos,
      );

      if (!mounted) return;

      if (!exito) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _chatVM.errorMessage ??
                  'No se pudo eliminar el mensaje.',
            ),
          ),
        );

        _chatVM.clearError();

      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Mensaje eliminado'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }

    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error al eliminar el mensaje: $e',
          ),
        ),
      );
    }
  }

  // ==========================================
  // EDITAR MENSAJES
  // ==========================================

  void _abrirDialogoEditar(dynamic mensaje) {
    if (!_puedeEditar(mensaje)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'El tiempo para editar este mensaje '
            'ha terminado.',
          ),
        ),
      );

      return;
    }

    // El backend original todavía no tiene
    // una ruta funcional para editar mensajes.
    _mostrarFuncionPendiente('Editar mensaje');
  }

  // ==========================================
  // ENCABEZADO DEL CHAT
  // ==========================================

  PreferredSizeWidget _buildAppBar(
    String tituloChat,
  ) {
    return AppBar(
      backgroundColor:
          _scaffoldBg.withValues(alpha: 0.8),

      elevation: 0,
      foregroundColor: _onSurface,
      centerTitle: false,
      toolbarHeight: 68,
      titleSpacing: 0,

      leading: IconButton(
        icon: Icon(
          Icons.arrow_back,
          color: _onSurface,
        ),
        tooltip: 'Volver',
        onPressed: () => Navigator.pop(context),
      ),

      title: InkWell(
        onTap: _abrirDetalles,
        borderRadius: BorderRadius.circular(12),

        child: Row(
          children: [
            _buildAvatarChat(),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  Text(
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

                  if (!widget.esGrupo) ...[
                    const SizedBox(height: 3),

                    Row(
                      children: [
                        if (_enLinea &&
                            _presenciaDisponible) ...[
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: _colorEnLinea,
                              shape: BoxShape.circle,
                            ),
                          ),

                          const SizedBox(width: 5),
                        ],

                        Expanded(
                          child: Text(
                            _textoPresencia,

                            maxLines: 1,

                            overflow:
                                TextOverflow.ellipsis,

                            style: TextStyle(
                              fontSize: 11,

                              fontWeight:
                                  FontWeight.w400,

                              color: _enLinea &&
                                      _presenciaDisponible
                                  ? _colorEnLinea
                                  : _onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),

                  ] else ...[
                    const SizedBox(height: 3),

                    Text(
                      'Chat grupal',
                      style: TextStyle(
                        fontSize: 11,
                        color: _onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),

      actions: [
        // BOTÓN DE VIDEOLLAMADA
        IconButton(
          onPressed: _conectandoLlamada
              ? null
              : _videollamada,

          tooltip: widget.esGrupo
              ? 'Videollamada grupal'
              : 'Videollamada',

          icon: _conectandoLlamada
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _videocam,
                  ),
                )
              : Icon(
                  Icons.videocam_outlined,
                  color: _videocam,
                  size: 25,
                ),
        ),

        // DICCIONARIO PERSONALIZADO
        if (!widget.esGrupo)
          Container(
            margin: const EdgeInsets.only(
              right: 12,
            ),

            decoration: BoxDecoration(
              color: _accent.withValues(alpha: 0.1),
              borderRadius:
                  BorderRadius.circular(999),
            ),

            child: IconButton(
              icon: Icon(
                Icons.menu_book_outlined,
                size: 20,
                color: _accent,
              ),

              tooltip: 'Diccionario personalizado',

              onPressed: () {
                final auth =
                    context.read<AuthViewModel>();

                final usuarioId = auth.usuario?.id;

                if (widget.otroUsuarioId == null ||
                    usuarioId == null) {
                  return;
                }

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        DiccionarioView(
                      usuarioId: usuarioId,
                      contactoId:
                          widget.otroUsuarioId!,
                      contactoNombre: tituloChat,
                    ),
                  ),
                );
              },
            ),
          )

        else
          const SizedBox(width: 12),
      ],
    );
  }

  // ==========================================
  // PANTALLA SIN MENSAJES
  // ==========================================

  Widget _buildChatVacio() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,

        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 64,
            color: _onSurfaceVariant
                .withValues(alpha: 0.3),
          ),

          const SizedBox(height: 16),

          Text(
            'No hay mensajes aún',
            style: TextStyle(
              fontSize: 16,
              color: _onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Envía un mensaje para empezar',
            style: TextStyle(
              fontSize: 14,
              color: _onSurfaceVariant
                  .withValues(alpha: 0.6),
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ABRIR DETALLES DEL CONTACTO O GRUPO
  // ==========================================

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
          _fotoGrupo = actualizado.fotoGrupo ?? _fotoGrupo;
        });
      }
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              DetallesContactoView(
            nombre: _nombreMostrar ??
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

  // ==========================================
  // BURBUJA DE MENSAJE DE AUDIO
  // ==========================================

  Widget _buildMensajeAudio(
    dynamic mensaje,
    bool esPropio,
    String texto,
    ChatViewModel chatVM,
  ) {
    final transcribiendo =
        chatVM.estaTranscribiendo(mensaje.id);

    final original =
        (mensaje.textoOriginal ?? '').trim();

    final traducido = texto.trim();

    final tieneTexto =
        original.isNotEmpty || traducido.isNotEmpty;

    final textoPrincipal =
        !esPropio && traducido.isNotEmpty
            ? traducido
            : original;

    final mostrarSecundario =
        !esPropio &&
        original.isNotEmpty &&
        traducido.isNotEmpty &&
        traducido != original;

    final colorTexto =
        esPropio ? Colors.white : _onSurface;

    final colorSecundario =
        esPropio ? Colors.white70 : _onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,

      children: [
        // NOMBRE DEL REMITENTE EN GRUPOS
        if (widget.esGrupo &&
            !esPropio &&
            mensaje.remitenteNombre != null)
          Padding(
            padding: const EdgeInsets.only(
              bottom: 6,
            ),
            child: Text(
              mensaje.remitenteNombre!,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _accent,
              ),
            ),
          ),

        // REPRODUCTOR DE AUDIO
        if (mensaje.audioUrl != null &&
            mensaje.audioUrl!.isNotEmpty)
          AudioPlayerBubble(
            audioUrl: _completarUrl(
              mensaje.audioUrl!,
            ),
            esPropio: esPropio,
          )
        else
          Text(
            'Audio no disponible',
            style: TextStyle(
              color: colorSecundario,
              fontSize: 13,
            ),
          ),

        // INDICADOR DE TRANSCRIPCIÓN
        if (transcribiendo)
          Padding(
            padding: const EdgeInsets.only(
              top: 8,
              left: 8,
            ),

            child: Row(
              mainAxisSize: MainAxisSize.min,

              children: [
                SizedBox(
                  width: 14,
                  height: 14,

                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(
                      colorTexto,
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                Text(
                  'Transcribiendo...',
                  style: TextStyle(
                    fontSize: 12,
                    color: colorSecundario,
                  ),
                ),
              ],
            ),
          )

        // TEXTO TRANSCRITO Y TRADUCIDO
        else if (tieneTexto) ...[
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 8,
            ),

            child: Container(
              height: 1,
              color: colorSecundario.withValues(
                alpha: 0.25,
              ),
            ),
          ),

          if (textoPrincipal.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
              ),

              child: Text(
                textoPrincipal,

                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.35,
                  color: colorTexto,
                ),
              ),
            ),

          if (mostrarSecundario)
            Padding(
              padding: const EdgeInsets.only(
                top: 4,
                left: 8,
                right: 8,
              ),

              child: Text(
                original,

                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  height: 1.3,
                  color: colorSecundario,
                ),
              ),
            ),
        ],

        // HORA Y ESTADO DEL AUDIO
        Align(
          alignment: Alignment.centerRight,
          child: _estadoMensaje(
            mensaje,
            esPropio,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // BURBUJA DE MENSAJE DE TEXTO
  // ==========================================

  Widget _buildMensajeTexto(
    dynamic mensaje,
    bool esPropio,
    String texto,
  ) {
    final original =
        mensaje.textoOriginal ?? '';

    final tieneTraduccion =
        texto.isNotEmpty && texto != original;

    return IntrinsicWidth(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,

        children: [
          // NOMBRE DEL REMITENTE EN GRUPOS
          if (widget.esGrupo &&
              !esPropio &&
              mensaje.remitenteNombre != null)
            Padding(
              padding: const EdgeInsets.only(
                bottom: 5,
              ),

              child: Text(
                mensaje.remitenteNombre!,

                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _accent,
                ),
              ),
            ),

          // MENSAJE PROPIO
          if (esPropio)
            Text(
              original,

              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                height: 1.4,
                color: Colors.white,
              ),
            )

          // MENSAJE RECIBIDO
          else ...[
            Text(
              original,

              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                height: 1.4,
                color: tieneTraduccion
                    ? _onSurfaceVariant
                    : _onSurface,
              ),
            ),

            // SEPARADOR DE TRADUCCIÓN
            if (tieneTraduccion)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                ),

                child: Container(
                  height: 1,

                  color: _onSurfaceVariant
                      .withValues(alpha: 0.20),
                ),
              ),

            // TEXTO TRADUCIDO
            if (tieneTraduccion)
              Text(
                texto,

                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                  color: _onSurface,
                ),
              ),
          ],

          // HORA Y CONFIRMACIÓN DE LECTURA
          Align(
            alignment: Alignment.centerRight,

            child: _estadoMensaje(
              mensaje,
              esPropio,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // CONSTRUIR BURBUJA COMPLETA
  // ==========================================

  Widget _buildBurbujaMensaje({
    required dynamic mensaje,
    required bool esPropio,
    required String texto,
    required ChatViewModel chatVM,
  }) {
    return MouseRegion(
      onEnter: (_) {
        if (kIsWeb && mounted) {
          setState(() {
            _mensajeHoverId = mensaje.id;
          });
        }
      },

      onExit: (_) {
        if (kIsWeb && mounted) {
          setState(() {
            _mensajeHoverId = null;
          });
        }
      },

      child: GestureDetector(
        onLongPress: () {
          if (!kIsWeb) {
            _mostrarMenuMovil(
              mensaje,
              esPropio,
            );
          }
        },

        child: Stack(
          clipBehavior: Clip.none,

          children: [
            Container(
              margin: const EdgeInsets.only(
                bottom: 8,
              ),

              child: Align(
                alignment: esPropio
                    ? Alignment.centerRight
                    : Alignment.centerLeft,

                child: Container(
                  constraints: BoxConstraints(
                    maxWidth:
                        MediaQuery.of(context)
                                .size
                                .width *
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

                    borderRadius:
                        BorderRadius.circular(16),

                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: 0.05),

                        blurRadius: 8,

                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),

                  child: mensaje.tipo == 'audio'
                      ? _buildMensajeAudio(
                          mensaje,
                          esPropio,
                          texto,
                          chatVM,
                        )
                      : _buildMensajeTexto(
                          mensaje,
                          esPropio,
                          texto,
                        ),
                ),
              ),
            ),

            // MENÚ FLOTANTE PARA WEB
            if (kIsWeb)
              Positioned(
                top: -8,

                right: esPropio ? -12 : null,

                left: !esPropio ? -12 : null,

                child: IgnorePointer(
                  ignoring:
                      _mensajeHoverId != mensaje.id,

                  child: AnimatedOpacity(
                    opacity:
                        _mensajeHoverId == mensaje.id
                            ? 1.0
                            : 0.0,

                    duration: const Duration(
                      milliseconds: 100,
                    ),

                    child: _buildMenuWeb(
                      mensaje,
                      esPropio,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // LISTA DE MENSAJES
  // ==========================================

  Widget _buildListaMensajes(
    ChatViewModel chatVM,
    AuthViewModel auth,
  ) {
    final usuario = auth.usuario;

    // Solo mostrar mensajes de esta conversación.
    final mensajes = chatVM.mensajes
        .where(
          (mensaje) =>
              mensaje.conversacionId ==
              widget.conversacionId,
        )
        .toList();

    // Orden cronológico: antiguos arriba,
    // recientes abajo.
    mensajes.sort(
      (a, b) => a.fecha.compareTo(b.fecha),
    );

    if (mensajes.isEmpty) {
      return _buildChatVacio();
    }

    return ListView.builder(
      controller: _scrollController,

      keyboardDismissBehavior:
          ScrollViewKeyboardDismissBehavior.onDrag,

      padding: const EdgeInsets.fromLTRB(
        16,
        12,
        16,
        16,
      ),

      itemCount: mensajes.length,

      itemBuilder: (context, index) {
        final mensaje = mensajes[index];

        final esPropio =
            usuario?.id != null &&
            chatVM.esMensajePropio(
              mensaje,
              usuario!.id!,
            );

        final texto = usuario != null
            ? chatVM.obtenerTextoTraducido(
                mensaje,
                usuario.idiomaPredeterminado,
              )
            : (mensaje.textoOriginal ?? '');

        // MOSTRAR FECHA AL CAMBIAR DE DÍA
        final mostrarFecha =
            index == 0 ||
            !_mismoDia(
              mensajes[index - 1].fecha,
              mensaje.fecha,
            );

        return Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,

          children: [
            if (mostrarFecha)
              _separadorFecha(mensaje.fecha),

            _buildBurbujaMensaje(
              mensaje: mensaje,
              esPropio: esPropio,
              texto: texto,
              chatVM: chatVM,
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // BARRA INFERIOR DE MENSAJES
  // ==========================================

  Widget _buildBarraEscritura() {
    final tieneTexto =
        _mensajeController.text.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: _barraInferiorBg,

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: 0.02,
            ),

            blurRadius: 20,

            offset: const Offset(0, -4),
          ),
        ],
      ),

      child: SafeArea(
        top: false,

        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.end,

          children: [
            // CAMPO PARA ESCRIBIR
            if (!_grabandoAudio) ...[
              Expanded(
                child: TextField(
                  controller: _mensajeController,

                  style: TextStyle(
                    color: _onSurface,
                    fontSize: 15,
                  ),

                  cursorColor: _accent,

                  minLines: 1,
                  maxLines: 5,

                  textCapitalization:
                      TextCapitalization.sentences,

                  textInputAction:
                      TextInputAction.send,

                  decoration: InputDecoration(
                    hintText:
                        'Escribe un mensaje...',

                    hintStyle: TextStyle(
                      color: _onSurfaceVariant,
                    ),

                    filled: true,

                    fillColor: _campoFill,

                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(24),

                      borderSide: BorderSide.none,
                    ),

                    contentPadding:
                        const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),

                  onSubmitted: (_) {
                    if (!_enviando) {
                      _enviar();
                    }
                  },
                ),
              ),

              const SizedBox(width: 8),
            ],

            // GRABAR AUDIO
            if (!tieneTexto || _grabandoAudio)
              Flexible(
                flex: _grabandoAudio ? 1 : 0,

                fit: _grabandoAudio
                    ? FlexFit.tight
                    : FlexFit.loose,

                child: AudioRecorderButton(
                  key: const ValueKey(
                    'audio_recorder_unico',
                  ),

                  accentColor: _botonEnviar,

                  onGrabandoChanged: (grabando) {
                    if (mounted) {
                      setState(() {
                        _grabandoAudio = grabando;
                      });
                    }
                  },

                  onAudioListo: _enviarAudio,

                  onAudioBytesListo:
                      _enviarAudioBytes,
                ),
              )

            // BOTÓN DE ENVIAR
            else
              SizedBox(
                width: 46,
                height: 46,

                child: Material(
                  color: _botonEnviar,

                  shape: const CircleBorder(),

                  child: InkWell(
                    customBorder:
                        const CircleBorder(),

                    onTap:
                        _enviando ? null : _enviar,

                    child: Center(
                      child: _enviando
                          ? const SizedBox(
                              width: 19,
                              height: 19,

                              child:
                                  CircularProgressIndicator(
                                strokeWidth: 2,

                                valueColor:
                                    AlwaysStoppedAnimation<
                                        Color>(
                                  Colors.white,
                                ),
                              ),
                            )

                          : const Icon(
                              Icons.send,
                              color: Colors.white,
                              size: 20,
                            ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // PANTALLA PRINCIPAL DEL CHAT
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final chatVM =
        context.watch<ChatViewModel>();

    final auth =
        context.watch<AuthViewModel>();

    final cantidadMensajes = chatVM.mensajes
        .where(
          (mensaje) =>
              mensaje.conversacionId ==
              widget.conversacionId,
        )
        .length;

    // Desplazar cuando llegan nuevos mensajes.
    if (cantidadMensajes !=
        _cantidadMensajesAnterior) {

      _cantidadMensajesAnterior =
          cantidadMensajes;

      _scrollAlFinal();
    }

    final tituloChat = widget.esGrupo
        ? (_tituloGrupo ?? widget.titulo ?? 'Grupo')
        : (_nombreMostrar ??
            widget.otroUsuarioNombre ??
            'Chat');

    return Scaffold(
      backgroundColor: _scaffoldBg,

      resizeToAvoidBottomInset: true,

      // ENCABEZADO CON ESTADO EN LÍNEA
      appBar: _buildAppBar(tituloChat),

      body: Column(
        children: [
          // LISTA DE MENSAJES
          Expanded(
            child: _buildListaMensajes(
              chatVM,
              auth,
            ),
          ),

          // BARRA DE ESCRITURA Y AUDIO
          _buildBarraEscritura(),
        ],
      ),
    );
  }
}
