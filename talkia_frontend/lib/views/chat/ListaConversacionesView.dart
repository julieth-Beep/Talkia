import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/services/Contacto_Service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../data/services/Chat_Service.dart';
import '../../data/models/Conversacion_Model.dart';
import '../../widgets/avatar_persona.dart';
import '../../widgets/agregar_contacto_sheet.dart';
import '../../widgets/url_helper.dart';

import 'ChatView.dart';
import 'CrearGrupoView.dart';
import 'MisContactosView.dart';
import '../perfil/Configuracion.dart';

class ListaConversacionesView extends StatefulWidget {
  const ListaConversacionesView({super.key});

  @override
  State<ListaConversacionesView> createState() =>
      _ListaConversacionesViewState();
}

class _ListaConversacionesViewState
    extends State<ListaConversacionesView>
    with WidgetsBindingObserver {

  List<ConversacionModel> _conversaciones = [];

  bool _cargando = true;
  bool _consultando = false;
  bool _appActiva = true;
  bool _navegando = false;
  final Set<String> _favoritosEnProceso = <String>{};

  String? _errorCarga;

  Timer? _timerConversaciones;

  String _filtroSeleccionado = 'Todos';

  final TextEditingController _busquedaController =
      TextEditingController();

  final List<String> _filtros = [
    'Todos',
    'No leídos',
    'Favoritos',
    'Grupos',
  ];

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

  Color get _cardBg =>
      _isDark
          ? const Color(0xFF1B1D24)
          : Colors.white;

  Color get _fieldFill =>
      _isDark
          ? const Color(0xFF1B1D24)
          : Colors.white;

  Color get _fabBg =>
      _isDark
          ? const Color(0xFF4B4A66)
          : const Color.fromARGB(255, 122, 121, 167);

  Color get _botonPrimario =>
      _isDark
          ? const Color(0xFF4338CA)
          : const Color(0xFF4F46E5);

  Color get _colorEnLinea =>
      _isDark
          ? const Color(0xFF4ADE80)
          : const Color(0xFF16A34A);

  Color get _colorFavorito =>
      _isDark
          ? const Color(0xFFFBBF24)
          : const Color(0xFFD97706);

  // ==========================================
  // INICIALIZACIÓN
  // ==========================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    final estado =
        WidgetsBinding.instance.lifecycleState;

    _appActiva = estado == null ||
        estado == AppLifecycleState.resumed;

    _busquedaController.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      unawaited(_cargarConversaciones());

      _iniciarActualizacionAutomatica();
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

      if (!_navegando &&
          ModalRoute.of(context)?.isCurrent == true) {
        unawaited(_cargarConversaciones());
      }

      _iniciarActualizacionAutomatica();

    } else if (
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {

      _appActiva = false;

      _detenerActualizacionAutomatica();
    }
  }

  // ==========================================
  // ACTUALIZACIÓN AUTOMÁTICA
  // ==========================================

  void _iniciarActualizacionAutomatica() {
    _timerConversaciones?.cancel();

    if (!_appActiva || !mounted) return;

    // Actualizar cada 30 segundos para evitar
    // consultas excesivas a Firebase.
    _timerConversaciones = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (!mounted ||
            !_appActiva ||
            _navegando ||
            _consultando ||
            _favoritosEnProceso.isNotEmpty) {
          return;
        }

        if (ModalRoute.of(context)?.isCurrent != true) {
          return;
        }

        unawaited(_cargarConversaciones());
      },
    );
  }

  void _detenerActualizacionAutomatica() {
    _timerConversaciones?.cancel();
    _timerConversaciones = null;
  }

  // ==========================================
  // LIBERAR RECURSOS
  // ==========================================

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _detenerActualizacionAutomatica();

    _busquedaController.dispose();

    super.dispose();
  }

  // ==========================================
  // CARGAR CONVERSACIONES
  // ==========================================

  Future<void> _cargarConversaciones() async {
    if (!mounted || _consultando) return;

    final auth = context.read<AuthViewModel>();

    final usuarioId = auth.usuario?.id;

    if (usuarioId == null) {
      setState(() {
        _cargando = false;
        _conversaciones = [];
        _errorCarga = 'No hay una sesión activa.';
      });

      return;
    }

    setState(() => _consultando = true);

    try {
      final conversaciones =
          await ChatService.obtenerConversaciones(
        usuarioId,
      );

      if (!mounted) return;

      if (context.read<AuthViewModel>().usuario?.id !=
          usuarioId) {
        return;
      }

      conversaciones.sort(
        (a, b) => b.fechaActualizacion.compareTo(
          a.fechaActualizacion,
        ),
      );

      setState(() {
        _conversaciones = conversaciones;
        _cargando = false;
        _errorCarga = null;
      });

    } catch (e) {
      if (!mounted) return;

      final error = e.toString().replaceFirst(
        'Exception: ',
        '',
      );

      setState(() {
        _cargando = false;
        _errorCarga = error;
      });

      if (error.contains('RESOURCE_EXHAUSTED') ||
          error.contains('Quota exceeded') ||
          error.contains('Límite de uso de Firebase')) {

        _detenerActualizacionAutomatica();
      }

      debugPrint(
        'Error cargando conversaciones: $error',
      );

    } finally {
      if (mounted) setState(() => _consultando = false);
    }
  }

  // ==========================================
  // ACTUALIZACIÓN MANUAL
  // ==========================================

  Future<void> _actualizarManualmente() async {
    await _cargarConversaciones();

    if (mounted && _errorCarga == null) {
      _iniciarActualizacionAutomatica();
    }
  }

  // ==========================================
  // CONTADORES DE MENSAJES
  // ==========================================

  int get _totalNoLeidos {
    return _conversaciones.fold<int>(
      0,
      (total, conversacion) =>
          total + conversacion.cantidadNoLeidos,
    );
  }

  int get _cantidadChatsNoLeidos {
    return _conversaciones.where(
      (conv) => conv.tieneNoLeidos,
    ).length;
  }

  int get _cantidadFavoritos {
    return _conversaciones.where(
      (conv) => conv.esFavorito,
    ).length;
  }

  int get _cantidadGrupos {
    return _conversaciones.where(
      (conv) => conv.esGrupo,
    ).length;
  }

  String _contadorVisible(int cantidad) {
    return cantidad > 99
        ? '99+'
        : cantidad.toString();
  }

  // ==========================================
  // FILTRAR CONVERSACIONES
  // ==========================================

  List<ConversacionModel> get _conversacionesFiltradas {
    final busqueda =
        _busquedaController.text.trim().toLowerCase();

    final resultado = _conversaciones.where((conv) {
      bool cumpleFiltro;

      switch (_filtroSeleccionado) {
        case 'No leídos':
          cumpleFiltro = conv.tieneNoLeidos;
          break;

        case 'Favoritos':
          cumpleFiltro = conv.esFavorito;
          break;

        case 'Grupos':
          cumpleFiltro = conv.esGrupo;
          break;

        default:
          cumpleFiltro = true;
      }

      if (!cumpleFiltro) return false;

      if (busqueda.isEmpty) return true;

      final nombre = conv.esGrupo
          ? (conv.nombre ?? 'Grupo')
          : _nombreContacto(conv);

      final username =
          conv.contacto?['username']?.toString() ?? '';

      final ultimoMensaje =
          _subtitulo(conv).toLowerCase();

      return nombre.toLowerCase().contains(busqueda) ||
          username.toLowerCase().contains(busqueda) ||
          ultimoMensaje.contains(busqueda);

    }).toList();

    resultado.sort(
      (a, b) => b.fechaActualizacion.compareTo(
        a.fechaActualizacion,
      ),
    );

    return resultado;
  }

  List<ConversacionModel> get _gruposFiltrados =>
      _conversacionesFiltradas.where(
        (conv) => conv.esGrupo,
      ).toList();

  List<ConversacionModel> get _chatsFiltrados =>
      _conversacionesFiltradas.where(
        (conv) => !conv.esGrupo,
      ).toList();

  // ==========================================
  // NOMBRE DEL CONTACTO
  // ==========================================

  String _nombreContacto(ConversacionModel conv) {
    return conv.nombreConversacion;
  }

  // ==========================================
  // VISTA PREVIA DEL ÚLTIMO MENSAJE
  // ==========================================

  String _subtitulo(ConversacionModel conv) {
    final auth = context.read<AuthViewModel>();

    final miIdioma =
        auth.usuario?.idiomaPredeterminado ??
        'Español';

    final usuarioId = auth.usuario?.id;

    if (!conv.tieneMensajes) {
      return conv.esGrupo
          ? '${conv.cantidadMiembros ?? conv.participantes.length} miembros'
          : 'Idioma: ${conv.idiomaContacto}';
    }

    final esPropio = usuarioId != null &&
        conv.ultimoMensajeEsPropio(usuarioId);

    final texto = esPropio
        ? (conv.ultimoMensaje ?? '')
        : conv.obtenerUltimoMensaje(miIdioma);

    return esPropio
        ? 'Tú: $texto'
        : texto;
  }

  // ==========================================
  // NAVEGACIÓN Y ACTUALIZACIÓN
  // ==========================================

  Future<void> _navegarA(Widget pantalla) async {
    if (!mounted || _navegando) return;

    _navegando = true;

    _detenerActualizacionAutomatica();

    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => pantalla,
        ),
      );

    } finally {
      _navegando = false;

      if (mounted) {
        await _cargarConversaciones();

        if (mounted && _errorCarga == null) {
          _iniciarActualizacionAutomatica();
        }
      }
    }
  }

  // ==========================================
  // ABRIR CHAT INDIVIDUAL
  // ==========================================

  Future<void> _abrirChatIndividual(
    ConversacionModel conv,
  ) async {
    final contactoId = conv.contactoId;

    if (contactoId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'El contacto ya no está disponible.',
          ),
        ),
      );

      return;
    }

    await _navegarA(
      ChatView(
        conversacionId: conv.id,
        otroUsuarioId: contactoId,
        otroUsuarioNombre: _nombreContacto(conv),
      ),
    );
  }

  // ==========================================
  // ABRIR CHAT GRUPAL
  // ==========================================

  Future<void> _abrirChatGrupo(
    ConversacionModel grupo,
  ) async {
    await _navegarA(
      ChatView(
        conversacionId: grupo.id,
        titulo: grupo.nombre ?? 'Grupo',
        esGrupo: true,
      ),
    );
  }

  // ==========================================
  // CREAR GRUPO
  // ==========================================

  Future<void> _crearGrupo() async {
    await _navegarA(
      const CrearGrupoView(),
    );
  }

  // ==========================================
  // CONFIGURACIÓN
  // ==========================================

  Future<void> _config() async {
    await _navegarA(
      const ConfigView(),
    );
  }

  // ==========================================
  // MIS CONTACTOS
  // ==========================================

  Future<void> _abrirMisContactos() async {
    await _navegarA(
      const MisContactosView(),
    );
  }

  // ==========================================
  // AGREGAR CONTACTO
  // ==========================================

  Future<void> _agregarContacto() async {
    final auth = context.read<AuthViewModel>();

    final usuarioId = auth.usuario?.id;

    if (usuarioId == null || _navegando) {
      return;
    }

    _navegando = true;

    _detenerActualizacionAutomatica();

    try {
      await showModalBottomSheet(
        context: context,
        backgroundColor: _scaffoldBg,
        isScrollControlled: true,
        useSafeArea: true,

        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(24),
          ),
        ),

        builder: (sheetContext) =>
            AgregarContactoSheet(
          duenoId: usuarioId,

          onContactoAgregado: () {
            Navigator.pop(sheetContext);
          },
        ),
      );

    } finally {
      _navegando = false;

      if (mounted) {
        await _cargarConversaciones();

        if (mounted && _errorCarga == null) {
          _iniciarActualizacionAutomatica();
        }
      }
    }
  }

    // ==========================================
  // ENCABEZADO PRINCIPAL
  // ==========================================

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Chats',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: _onSurface,
              letterSpacing: -0.5,
            ),
          ),

          // TOTAL DE MENSAJES PENDIENTES
          if (_totalNoLeidos > 0) ...[
            const SizedBox(width: 10),

            Container(
              constraints: const BoxConstraints(
                minWidth: 24,
                minHeight: 24,
              ),

              padding: const EdgeInsets.symmetric(
                horizontal: 7,
                vertical: 3,
              ),

              decoration: BoxDecoration(
                color: _botonPrimario,
                borderRadius: BorderRadius.circular(20),
              ),

              child: Center(
                child: Text(
                  _contadorVisible(_totalNoLeidos),

                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),

      backgroundColor: _scaffoldBg,
      foregroundColor: _onSurface,
      elevation: 0,
      centerTitle: false,

      leading: IconButton(
        icon: Icon(
          Icons.arrow_back,
          color: _onSurface,
        ),

        tooltip: 'Volver',

        onPressed: () {
          Navigator.pop(context);
        },
      ),

      actions: [
        // ACTUALIZAR CONVERSACIONES
        IconButton(
          tooltip: 'Actualizar conversaciones',

          onPressed: _consultando
              ? null
              : _actualizarManualmente,

          icon: Icon(
            Icons.refresh_rounded,
            color: _onSurfaceVariant,
            size: 22,
          ),
        ),

        // MENÚ ORIGINAL DE TALKIA
        PopupMenuButton<String>(
          icon: Icon(
            Icons.more_vert,
            color: _onSurface,
          ),

          color: _cardBg,

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),

          onSelected: (value) {
            switch (value) {
              case 'agregar_contacto':
                _agregarContacto();
                break;

              case 'crear_grupo':
                _crearGrupo();
                break;

              case 'mis_contactos':
                _abrirMisContactos();
                break;

              case 'config':
                _config();
                break;
            }
          },

          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'agregar_contacto',

              child: Row(
                children: [
                  Icon(
                    Icons.person_add,
                    size: 20,
                    color: _accent,
                  ),

                  const SizedBox(width: 12),

                  const Text('Agregar contacto'),
                ],
              ),
            ),

            PopupMenuItem(
              value: 'crear_grupo',

              child: Row(
                children: [
                  Icon(
                    Icons.group_add,
                    size: 20,
                    color: _accent,
                  ),

                  const SizedBox(width: 12),

                  const Text('Crear grupo'),
                ],
              ),
            ),

            PopupMenuItem(
              value: 'mis_contactos',

              child: Row(
                children: [
                  Icon(
                    Icons.contacts_outlined,
                    size: 20,
                    color: _accent,
                  ),

                  const SizedBox(width: 12),

                  const Text('Mis contactos'),
                ],
              ),
            ),

            const PopupMenuDivider(),

            PopupMenuItem(
              value: 'config',

              child: Row(
                children: [
                  Icon(
                    Icons.settings_outlined,
                    size: 20,
                    color: _onSurfaceVariant,
                  ),

                  const SizedBox(width: 12),

                  const Text('Ajustes'),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(width: 4),
      ],
    );
  }

  // ==========================================
  // BUSCADOR DE CONVERSACIONES
  // ==========================================

  Widget _buildBuscador() {
    final buscando =
        _busquedaController.text.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        16,
        8,
        16,
        8,
      ),

      child: TextField(
        controller: _busquedaController,

        cursorColor: _accent,

        style: TextStyle(
          fontSize: 14,
          color: _onSurface,
        ),

        decoration: InputDecoration(
          hintText: 'Buscar conversaciones o grupos...',

          hintStyle: TextStyle(
            color: _onSurfaceVariant,
            fontSize: 14,
          ),

          prefixIcon: Icon(
            Icons.search,
            color: _onSurfaceVariant,
          ),

          suffixIcon: buscando
              ? IconButton(
                  tooltip: 'Limpiar búsqueda',

                  icon: Icon(
                    Icons.close,
                    color: _onSurfaceVariant,
                  ),

                  onPressed: () {
                    _busquedaController.clear();
                  },
                )
              : null,

          filled: true,

          fillColor: _fieldFill,

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),

          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),

            borderSide: BorderSide(
              color: _accent.withValues(alpha: 0.5),
              width: 1,
            ),
          ),

          contentPadding: const EdgeInsets.symmetric(
            vertical: 12,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // CANTIDAD DE CHATS POR FILTRO
  // ==========================================

  int _cantidadFiltro(String filtro) {
    switch (filtro) {
      case 'No leídos':
        return _cantidadChatsNoLeidos;

      case 'Favoritos':
        return _cantidadFavoritos;

      case 'Grupos':
        return _cantidadGrupos;

      default:
        return _conversaciones.length;
    }
  }

  // ==========================================
  // FILTROS VISUALES
  // ==========================================

  Widget _buildFiltros() {
    return SizedBox(
      height: 48,

      child: ListView.separated(
        scrollDirection: Axis.horizontal,

        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 5,
        ),

        itemCount: _filtros.length,

        separatorBuilder: (_, __) =>
            const SizedBox(width: 8),

        itemBuilder: (context, index) {
          final filtro = _filtros[index];

          final seleccionado =
              _filtroSeleccionado == filtro;

          final cantidad = _cantidadFiltro(filtro);

          return Material(
            color: Colors.transparent,

            child: InkWell(
              borderRadius: BorderRadius.circular(24),

              onTap: () {
                setState(() {
                  _filtroSeleccionado = filtro;
                });
              },

              child: AnimatedContainer(
                duration: const Duration(
                  milliseconds: 180,
                ),

                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),

                decoration: BoxDecoration(
                  color: seleccionado
                      ? _botonPrimario
                      : _cardBg,

                  borderRadius:
                      BorderRadius.circular(24),

                  border: Border.all(
                    color: seleccionado
                        ? _botonPrimario
                        : _onSurfaceVariant.withValues(
                            alpha: 0.12,
                          ),
                  ),
                ),

                child: Row(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    Text(
                      filtro,

                      style: TextStyle(
                        fontSize: 12,

                        fontWeight: seleccionado
                            ? FontWeight.w600
                            : FontWeight.w500,

                        color: seleccionado
                            ? Colors.white
                            : _onSurfaceVariant,
                      ),
                    ),

                    if (filtro == 'No leídos' &&
                        cantidad > 0) ...[
                      const SizedBox(width: 6),

                      Container(
                        padding:
                            const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),

                        decoration: BoxDecoration(
                          color: seleccionado
                              ? Colors.white.withValues(
                                  alpha: 0.2,
                                )
                              : _accent.withValues(
                                  alpha: 0.12,
                                ),

                          borderRadius:
                              BorderRadius.circular(12),
                        ),

                        child: Text(
                          _contadorVisible(cantidad),

                          style: TextStyle(
                            fontSize: 10,

                            fontWeight: FontWeight.w700,

                            color: seleccionado
                                ? Colors.white
                                : _accent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ==========================================
  // INDICADOR DE ACTUALIZACIÓN
  // ==========================================

  Widget _buildIndicadorActualizacion() {
    return SizedBox(
      height: 2,

      child: _consultando
          ? LinearProgressIndicator(
              color: _accent,

              backgroundColor:
                  _accent.withValues(alpha: 0.08),
            )
          : const SizedBox.shrink(),
    );
  }

  // ==========================================
  // MENSAJE DE ERROR DE CONEXIÓN
  // ==========================================

  Widget _buildAvisoError() {
    if (_errorCarga == null) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(
        16,
        8,
        16,
        8,
      ),

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: _isDark
            ? const Color(0xFF382B22)
            : const Color(0xFFFFF4E5),

        borderRadius: BorderRadius.circular(12),
      ),

      child: Row(
        children: [
          Icon(
            Icons.info_outline,

            color: _isDark
                ? const Color(0xFFFBBF24)
                : const Color(0xFFB45309),

            size: 20,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              _errorCarga!,

              maxLines: 3,

              overflow: TextOverflow.ellipsis,

              style: TextStyle(
                fontSize: 12,
                color: _onSurface,
              ),
            ),
          ),

          TextButton(
            onPressed: _consultando
                ? null
                : _actualizarManualmente,

            child: Text(
              'Reintentar',

              style: TextStyle(
                color: _accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // PANTALLA SIN CONVERSACIONES
  // ==========================================

  Widget _buildSinConversaciones() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),

      children: [
        SizedBox(
          height:
              MediaQuery.of(context).size.height * 0.5,

          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
            ),

            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,

              children: [
                Icon(
                  Icons.chat_bubble_outline,

                  size: 64,

                  color: _onSurfaceVariant.withValues(
                    alpha: 0.3,
                  ),
                ),

                const SizedBox(height: 16),

                Text(
                  _errorCarga != null
                      ? 'No se pudieron cargar los chats'
                      : 'Aún no tienes conversaciones',

                  textAlign: TextAlign.center,

                  style: TextStyle(
                    fontSize: 16,
                    color: _onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  _errorCarga != null
                      ? 'Comprueba tu conexión e intenta nuevamente.'
                      : 'Agrega un contacto para comenzar a conversar.',

                  textAlign: TextAlign.center,

                  style: TextStyle(
                    fontSize: 14,
                    color: _onSurfaceVariant,
                  ),
                ),

                const SizedBox(height: 20),

                ElevatedButton.icon(
                  onPressed: _errorCarga != null
                      ? _actualizarManualmente
                      : _agregarContacto,

                  icon: Icon(
                    _errorCarga != null
                        ? Icons.refresh
                        : Icons.person_add_outlined,

                    size: 18,
                  ),

                  label: Text(
                    _errorCarga != null
                        ? 'Reintentar'
                        : 'Agregar contacto',
                  ),

                  style: ElevatedButton.styleFrom(
                    backgroundColor: _botonPrimario,
                    foregroundColor: Colors.white,

                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),

                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(14),
                    ),

                    elevation: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // PANTALLA SIN RESULTADOS DEL FILTRO
  // ==========================================

  Widget _buildSinResultados() {
    String titulo;
    String descripcion;
    IconData icono;

    if (_busquedaController.text.trim().isNotEmpty) {
      titulo = 'Sin resultados';

      descripcion =
          'No encontramos conversaciones con esa búsqueda.';

      icono = Icons.search_off_rounded;

    } else {
      switch (_filtroSeleccionado) {
        case 'No leídos':
          titulo = 'Estás al día';

          descripcion =
              'No tienes mensajes pendientes por leer.';

          icono = Icons.done_all_rounded;
          break;

        case 'Favoritos':
          titulo = 'No tienes favoritos';

          descripcion =
              'Aquí aparecerán tus contactos favoritos.';

          icono = Icons.star_border_rounded;
          break;

        case 'Grupos':
          titulo = 'No tienes grupos';

          descripcion =
              'Crea un grupo para conversar con varias personas.';

          icono = Icons.group_outlined;
          break;

        default:
          titulo = 'Sin conversaciones';

          descripcion =
              'No hay conversaciones disponibles.';

          icono = Icons.chat_bubble_outline;
      }
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),

      children: [
        SizedBox(
          height: 280,

          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
            ),

            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,

              children: [
                Icon(
                  icono,

                  size: 54,

                  color: _accent.withValues(alpha: 0.5),
                ),

                const SizedBox(height: 16),

                Text(
                  titulo,

                  textAlign: TextAlign.center,

                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: _onSurface,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  descripcion,

                  textAlign: TextAlign.center,

                  style: TextStyle(
                    fontSize: 13,
                    color: _onSurfaceVariant,
                  ),
                ),

                const SizedBox(height: 12),

                TextButton(
                  onPressed: () {
                    if (_filtroSeleccionado == 'Grupos' &&
                        _busquedaController.text
                            .trim()
                            .isEmpty) {
                      _crearGrupo();

                    } else {
                      _busquedaController.clear();

                      setState(() {
                        _filtroSeleccionado = 'Todos';
                      });
                    }
                  },

                  child: Text(
                    _filtroSeleccionado == 'Grupos' &&
                            _busquedaController.text
                                .trim()
                                .isEmpty
                        ? 'Crear grupo'
                        : 'Ver todas las conversaciones',

                    style: TextStyle(
                      color: _accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // TÍTULO DE CADA SECCIÓN
  // ==========================================

  Widget _buildTituloSeccion(
    String titulo,
    int cantidad,
  ) {
    return Padding(
      padding: const EdgeInsets.only(
        top: 12,
        bottom: 10,
        left: 4,
        right: 4,
      ),

      child: Row(
        children: [
          Text(
            titulo,

            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _onSurfaceVariant,
            ),
          ),

          const SizedBox(width: 7),

          Text(
            '$cantidad',

            style: TextStyle(
              fontSize: 12,

              color: _onSurfaceVariant.withValues(
                alpha: 0.7,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // LISTA PRINCIPAL DE CONVERSACIONES
  // ==========================================

  Widget _buildListaConversaciones() {
    final gruposAMostrar = _gruposFiltrados;

    final chatsAMostrar = _chatsFiltrados;

    final hayResultados =
        gruposAMostrar.isNotEmpty ||
        chatsAMostrar.isNotEmpty;

    if (_conversaciones.isEmpty) {
      return _buildSinConversaciones();
    }

    if (!hayResultados) {
      return _buildSinResultados();
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),

      padding: const EdgeInsets.fromLTRB(
        16,
        0,
        16,
        90,
      ),

      children: [
        // CONSERVAR SECCIÓN DE GRUPOS
        if (gruposAMostrar.isNotEmpty) ...[
          _buildTituloSeccion(
            'Grupos',
            gruposAMostrar.length,
          ),

          ...gruposAMostrar.map(
            (grupo) => _buildConversacionTile(
              conv: grupo,

              titulo: grupo.nombre ?? 'Grupo',

              subtitulo: _subtitulo(grupo),

              esGrupo: true,

              fotoUrl: '',

              onTap: () {
                _abrirChatGrupo(grupo);
              },
            ),
          ),
        ],

        // CONSERVAR SECCIÓN DE CHATS INDIVIDUALES
        if (chatsAMostrar.isNotEmpty) ...[
          _buildTituloSeccion(
            'Conversaciones',
            chatsAMostrar.length,
          ),

          ...chatsAMostrar.map(
            (conv) => _buildConversacionTile(
              conv: conv,

              titulo: _nombreContacto(conv),

              subtitulo: _subtitulo(conv),

              esGrupo: false,

              fotoUrl: UrlHelper.completar(
                conv.fotoUrl,
              ),

              onTap: () {
                _abrirChatIndividual(conv);
              },
            ),
          ),
        ],
      ],
    );
  }

  // ==========================================
  // PANTALLA PRINCIPAL
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _scaffoldBg,

      appBar: _buildAppBar(),

      // BOTÓN ORIGINAL DE CONTACTOS
      floatingActionButton: FloatingActionButton(
        onPressed: _abrirMisContactos,

        backgroundColor: _fabBg,

        foregroundColor: Colors.white,

        tooltip: 'Mis contactos',

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),

        child: const Icon(Icons.contacts),
      ),

      body: _cargando
          ? Center(
              child: CircularProgressIndicator(
                color: _accent,
              ),
            )

          : Column(
              children: [
                // BUSCADOR
                _buildBuscador(),

                // FILTROS
                _buildFiltros(),

                const SizedBox(height: 4),

                // INDICADOR DE CARGA
                _buildIndicadorActualizacion(),

                // ERRORES DE CONEXIÓN
                if (_errorCarga != null)
                  _buildAvisoError(),

                // LISTA DE CONVERSACIONES
                Expanded(
                  child: RefreshIndicator(
                    color: _accent,

                    backgroundColor: _cardBg,

                    onRefresh: _actualizarManualmente,

                    child: _buildListaConversaciones(),
                  ),
                ),
              ],
            ),
    );
  }

   // ==========================================
  // AVATAR DE LA CONVERSACIÓN
  // ==========================================

  Widget _buildAvatar({
    required ConversacionModel conv,
    required bool esGrupo,
    required String fotoUrl,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          backgroundColor:
              _accent.withValues(alpha: 0.1),

          radius: 24,

          child: ClipOval(
            child: esGrupo
                ? Icon(
                    Icons.group,
                    color: _accent,
                    size: 22,
                  )
                : fotoUrl.isNotEmpty
                    ? Image.network(
                        fotoUrl,
                        fit: BoxFit.cover,
                        width: 48,
                        height: 48,

                        errorBuilder: (_, __, ___) =>
                            AvatarPersona(
                          color: _accent,
                        ),
                      )
                    : AvatarPersona(
                        color: _accent,
                      ),
          ),
        ),

        // PUNTO VERDE DE CONEXIÓN
        if (!esGrupo && conv.enLinea)
          Positioned(
            bottom: 0,
            right: 0,

            child: Tooltip(
              message: 'En línea',

              child: Container(
                width: 14,
                height: 14,

                decoration: BoxDecoration(
                  color: _colorEnLinea,

                  shape: BoxShape.circle,

                  border: Border.all(
                    color: _cardBg,
                    width: 2.5,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ==========================================
  // NOMBRE DE LA CONVERSACIÓN
  // ==========================================

  Widget _buildNombreConversacion({
    required ConversacionModel conv,
    required String titulo,
  }) {
    return Row(
      children: [
        Flexible(
          child: Text(
            titulo,

            maxLines: 1,

            overflow: TextOverflow.ellipsis,

            style: TextStyle(
              fontSize: 16,

              fontWeight: conv.tieneNoLeidos
                  ? FontWeight.w700
                  : FontWeight.w600,

              color: _onSurface,
            ),
          ),
        ),

        // INDICADOR DE CONTACTO FAVORITO
        if (conv.esFavorito) ...[
          const SizedBox(width: 5),

          Tooltip(
            message: 'Contacto favorito',

            child: Icon(
              Icons.star_rounded,
              size: 17,
              color: _colorFavorito,
            ),
          ),
        ],
      ],
    );
  }

  // ==========================================
  // VISTA PREVIA DEL ÚLTIMO MENSAJE
  // ==========================================

  Widget _buildUltimoMensaje({
    required ConversacionModel conv,
    required String subtitulo,
  }) {
    final esAudio =
        (conv.ultimoMensaje ?? '')
            .contains('Nota de voz');

    final color = conv.tieneNoLeidos
        ? _onSurface
        : _onSurfaceVariant;

    return Row(
      children: [
        if (esAudio) ...[
          Icon(
            Icons.mic_none_rounded,
            size: 16,
            color: color,
          ),

          const SizedBox(width: 4),
        ],

        Expanded(
          child: Text(
            esAudio
                ? subtitulo.replaceAll('🎤', '').trim()
                : subtitulo,

            maxLines: 1,

            overflow: TextOverflow.ellipsis,

            style: TextStyle(
              fontSize: 14,

              fontWeight: conv.tieneNoLeidos
                  ? FontWeight.w500
                  : FontWeight.w400,

              color: color,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // ESTADO DE CONEXIÓN Y ÚLTIMA ACTIVIDAD
  // ==========================================

  Widget _buildEstadoConexion(
    ConversacionModel conv,
  ) {
    if (conv.esGrupo) {
      return Text(
        '${conv.cantidadMiembros ?? conv.participantes.length} miembros',

        maxLines: 1,

        overflow: TextOverflow.ellipsis,

        style: TextStyle(
          fontSize: 11,
          color: _onSurfaceVariant,
        ),
      );
    }

    return Row(
      children: [
        if (conv.enLinea) ...[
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
            conv.textoPresencia,

            maxLines: 1,

            overflow: TextOverflow.ellipsis,

            style: TextStyle(
              fontSize: 11,

              fontWeight: conv.enLinea
                  ? FontWeight.w500
                  : FontWeight.w400,

              color: conv.enLinea
                  ? _colorEnLinea
                  : _onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // CONTADOR DE MENSAJES NO LEÍDOS
  // ==========================================

  Widget _buildContadorNoLeidos(
    ConversacionModel conv,
  ) {
    if (!conv.tieneNoLeidos) {
      return const SizedBox.shrink();
    }

    return Tooltip(
      message:
          '${conv.cantidadNoLeidos} mensajes sin leer',

      child: Container(
        constraints: const BoxConstraints(
          minWidth: 23,
          minHeight: 23,
        ),

        padding: const EdgeInsets.symmetric(
          horizontal: 7,
          vertical: 4,
        ),

        decoration: BoxDecoration(
          color: _botonPrimario,

          borderRadius: BorderRadius.circular(20),
        ),

        child: Text(
          conv.contadorVisible,

          textAlign: TextAlign.center,

          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // HORA DEL ÚLTIMO MENSAJE
  // ==========================================

  Widget _buildHoraUltimoMensaje(
    ConversacionModel conv,
  ) {
    if (!conv.tieneMensajes) {
      return const SizedBox.shrink();
    }

    return Text(
      conv.horaUltimoMensaje,

      maxLines: 1,

      style: TextStyle(
        fontSize: 11,

        fontWeight: conv.tieneNoLeidos
            ? FontWeight.w600
            : FontWeight.w400,

        color: conv.tieneNoLeidos
            ? _accent
            : _onSurfaceVariant,
      ),
    );
  }

  // ==========================================
  // ICONO ORIGINAL DE CONVERSACIÓN
  // ==========================================

  Widget _buildIconoConversacion() {
    return Container(
      padding: const EdgeInsets.all(5),

      decoration: BoxDecoration(
        color: _accent.withValues(alpha: 0.08),

        borderRadius: BorderRadius.circular(999),
      ),

      child: Icon(
        Icons.chat_bubble_outline,
        size: 16,
        color: _accent,
      ),
    );
  }

  // ==========================================
  // INFORMACIÓN DEL LADO DERECHO
  // ==========================================

  Widget _buildInformacionDerecha(
    ConversacionModel conv,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,

      crossAxisAlignment: CrossAxisAlignment.end,

      children: [
        _buildHoraUltimoMensaje(conv),

        if (conv.tieneMensajes)
          const SizedBox(height: 7),

        if (conv.tieneNoLeidos)
          _buildContadorNoLeidos(conv)
        else
          _buildIconoConversacion(),
      ],
    );
  }

  // ==========================================
  // MENÚ DE OPCIONES DE LA CONVERSACIÓN
  // ==========================================

  void _mostrarOpcionesConversacion(
    ConversacionModel conv,
    String titulo,
  ) {
    showModalBottomSheet(
      context: context,

      backgroundColor: _cardBg,

      useSafeArea: true,

      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),

      builder: (sheetContext) {
        return SafeArea(
          child: Wrap(
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(
                    top: 10,
                    bottom: 14,
                  ),

                  width: 36,
                  height: 4,

                  decoration: BoxDecoration(
                    color: _onSurfaceVariant.withValues(
                      alpha: 0.3,
                    ),

                    borderRadius:
                        BorderRadius.circular(10),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(
                  20,
                  4,
                  20,
                  14,
                ),

                child: Row(
                  children: [
                    _buildAvatar(
                      conv: conv,
                      esGrupo: conv.esGrupo,

                      fotoUrl: UrlHelper.completar(
                        conv.fotoUrl,
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,

                        children: [
                          Text(
                            titulo,

                            maxLines: 1,

                            overflow:
                                TextOverflow.ellipsis,

                            style: TextStyle(
                              fontSize: 17,

                              fontWeight:
                                  FontWeight.w700,

                              color: _onSurface,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Text(
                            conv.textoPresencia,

                            style: TextStyle(
                              fontSize: 12,

                              color: conv.enLinea
                                  ? _colorEnLinea
                                  : _onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // ABRIR CONVERSACIÓN
              ListTile(
                leading: Icon(
                  Icons.chat_bubble_outline,
                  color: _accent,
                ),

                title: Text(
                  'Abrir conversación',

                  style: TextStyle(
                    color: _onSurface,
                  ),
                ),

                onTap: () {
                  Navigator.pop(sheetContext);

                  if (conv.esGrupo) {
                    _abrirChatGrupo(conv);
                  } else {
                    _abrirChatIndividual(conv);
                  }
                },
              ),

              // AGREGAR O QUITAR FAVORITO
              if (!conv.esGrupo)
                ListTile(
                  leading: Icon(
                    conv.esFavorito
                        ? Icons.star_border_rounded
                        : Icons.star_rounded,
                    color: _colorFavorito,
                  ),
                  title: Text(
                    conv.esFavorito
                        ? 'Quitar de favoritos'
                        : 'Agregar a favoritos',
                    style: TextStyle(color: _onSurface),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _cambiarFavorito(conv);
                  },
                ),

              // MARCAR MENSAJES COMO LEÍDOS
              if (conv.tieneNoLeidos)
                ListTile(
                  leading: Icon(
                    Icons.done_all_rounded,
                    color: _accent,
                  ),

                  title: Text(
                    'Marcar como leído',

                    style: TextStyle(
                      color: _onSurface,
                    ),
                  ),

                  onTap: () {
                    Navigator.pop(sheetContext);

                    _marcarConversacionLeida(conv);
                  },
                ),

              // ACTUALIZAR INFORMACIÓN
              ListTile(
                leading: Icon(
                  Icons.refresh_rounded,
                  color: _accent,
                ),

                title: Text(
                  'Actualizar conversación',

                  style: TextStyle(
                    color: _onSurface,
                  ),
                ),

                onTap: () {
                  Navigator.pop(sheetContext);

                  _actualizarManualmente();
                },
              ),

              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  // AGREGAR O QUITAR FAVORITOS EN FIREBASE

  Future<void> _cambiarFavorito(ConversacionModel conv) async {
    final contactoId = conv.contactoId;
    if (!mounted || conv.esGrupo || contactoId == null) return;

    if (!conv.esContacto) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(
          'Primero debes agregar este usuario a tus contactos.',
        )),
      );
      return;
    }

    if (!_favoritosEnProceso.add(contactoId)) return;
    final usuarioId = context.read<AuthViewModel>().usuario?.id;
    final nuevoEstado = !conv.esFavorito;

    try {
      while (_consultando && mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (!mounted || context.read<AuthViewModel>().usuario?.id != usuarioId) return;
      await ContactoService.actualizarFavoritoPorUsuario(
        contactoId: contactoId,
        favorito: nuevoEstado,
      );
      if (!mounted || context.read<AuthViewModel>().usuario?.id != usuarioId) return;

      setState(() {
        _conversaciones = _conversaciones.map((c) {
          return c.contactoId == contactoId && !c.esGrupo
              ? c.copyWith(esFavorito: nuevoEstado)
              : c;
        }).toList();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(nuevoEstado
            ? 'Contacto agregado a favoritos.'
            : 'Contacto eliminado de favoritos.')),
      );
      await _cargarConversaciones();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      _favoritosEnProceso.remove(contactoId);
    }
  }

  // ==========================================
  // MARCAR CONVERSACIÓN COMO LEÍDA
  // ==========================================

  Future<void> _marcarConversacionLeida(
    ConversacionModel conv,
  ) async {
    final usuarioId =
        context.read<AuthViewModel>().usuario?.id;

    if (usuarioId == null) return;

    try {
      await ChatService.marcarComoLeidos(
        conversacionId: conv.id,
        userId: usuarioId,
      );

      if (!mounted) return;

      // Consultar nuevamente el contador real
      // confirmado por el servidor.
      await _cargarConversaciones();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Conversación marcada como leída.',
          ),

          duration: Duration(seconds: 2),

          behavior: SnackBarBehavior.floating,
        ),
      );

    } catch (e) {
      if (!mounted) return;

      final error = e.toString().replaceFirst(
        'Exception: ',
        '',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),

          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ==========================================
  // TARJETA PRINCIPAL DE CONVERSACIÓN
  // ==========================================

  Widget _buildConversacionTile({
    required ConversacionModel conv,
    required String titulo,
    required String subtitulo,
    required bool esGrupo,
    required String fotoUrl,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),

      decoration: BoxDecoration(
        color: _cardBg,

        borderRadius: BorderRadius.circular(16),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: 0.05,
            ),

            blurRadius: 10,

            offset: const Offset(0, 2),
          ),
        ],
      ),

      child: Material(
        color: Colors.transparent,

        borderRadius: BorderRadius.circular(16),

        child: InkWell(
          borderRadius: BorderRadius.circular(16),

          onTap: onTap,

          onLongPress: () {
            _mostrarOpcionesConversacion(
              conv,
              titulo,
            );
          },

          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),

            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment.center,

              children: [
                // AVATAR CON INDICADOR VERDE
                _buildAvatar(
                  conv: conv,
                  esGrupo: esGrupo,
                  fotoUrl: fotoUrl,
                ),

                const SizedBox(width: 12),

                // INFORMACIÓN PRINCIPAL
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      // NOMBRE Y FAVORITO
                      _buildNombreConversacion(
                        conv: conv,
                        titulo: titulo,
                      ),

                      const SizedBox(height: 5),

                      // ÚLTIMO MENSAJE
                      _buildUltimoMensaje(
                        conv: conv,
                        subtitulo: subtitulo,
                      ),

                      const SizedBox(height: 4),

                      // EN LÍNEA O ÚLTIMA CONEXIÓN
                      if (!esGrupo || conv.tieneMensajes)
                        _buildEstadoConexion(conv),
                    ],
                  ),
                ),

                const SizedBox(width: 10),

                // HORA Y MENSAJES PENDIENTES
                _buildInformacionDerecha(conv),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
