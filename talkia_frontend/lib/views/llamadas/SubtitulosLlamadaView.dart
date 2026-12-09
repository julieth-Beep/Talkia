import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/permisos.dart';
import '../../data/services/Reconocimiento_Voz_Service.dart';
import '../../data/services/Traduccion_Service.dart';
import '../../data/services/VideoCall_Service.dart';
import '../../data/services/HistorialService.dart';
import '../../viewmodels/auth_viewmodel.dart';

/// TAL-14 / TAL-22: videollamada con subtítulos traducidos.
///
///  1. Cada dispositivo reconoce SU PROPIA voz en el teléfono (speech_to_text)
///     y manda cada frase terminada a los demás por el canal de datos de
///     Jitsi, junto con su idioma.
///  2. Quien la recibe la traduce a su idioma (backend con caché y timeout,
///     TAL-21) y la muestra aquí.
///
/// Jitsi se abre a pantalla completa por encima de la app, así que los
/// subtítulos se ven en ESTA pantalla: al entrar a la llamada se minimiza a
/// ventana flotante (PiP). Tocar esa ventana vuelve a la llamada completa.
class SubtitulosLlamadaView extends StatefulWidget {
  final String conversacionId;
  final String otroUsuarioNombre;

  /// true cuando la llamada se abrió al aceptar una notificación entrante
  /// (solo para el Historial).
  final bool esEntrante;
  final bool esGrupo;

  const SubtitulosLlamadaView({
    super.key,
    required this.conversacionId,
    required this.otroUsuarioNombre,
    this.esEntrante = false,
    this.esGrupo = false,
  });

  @override
  State<SubtitulosLlamadaView> createState() => _SubtitulosLlamadaViewState();
}

enum _Fase { preparando, enLlamada, terminada }

class _SubtitulosLlamadaViewState extends State<SubtitulosLlamadaView> {
  final ReconocimientoVozService _voz = ReconocimientoVozService();

  _Fase _fase = _Fase.preparando;
  bool _subtitulosActivos = true;
  bool _minimizarAuto = true;
  String? _aviso;

  String _subtitulo = '';
  String _subtituloOriginal = '';
  String _loQueDije = '';
  int? _ultimaTraduccionMs;

  int _secuenciaLlegada = 0;
  int _secuenciaMostrada = 0;
  Timer? _temporizadorLimpieza;
  bool _colgadoPorNosotros = false;

  // Historial de videollamadas (se guarda en el dispositivo)
  String? _uid;
  DateTime? _inicioLlamada;
  bool _registrada = false;

  String get _miIdioma => context.read<AuthViewModel>().usuario?.idiomaPredeterminado ?? 'Español';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _iniciar());
  }

  Future<void> _iniciar() async {
    if (!mounted) return;
    final usuario = context.read<AuthViewModel>().usuario;
    if (usuario == null) {
      Navigator.pop(context);
      return;
    }
    _uid = usuario.id;

    // TAL-25: permiso explícito de cámara y micrófono, con explicación.
    final permitido = await PermisosService.asegurarCamaraYMicrofono(context);
    if (!mounted) return;
    if (!permitido) {
      Navigator.pop(context);
      return;
    }

    try {
      await VideoCallService.iniciarLlamada(
        conversacionId: widget.conversacionId,
        nombreUsuario: usuario.nombre,
        correoUsuario: usuario.correo,
        alUnirse: _alUnirse,
        alTerminar: _alTerminar,
        alRecibirTexto: _alRecibir,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo iniciar la videollamada: $e')),
      );
      Navigator.pop(context);
    }
  }

  // ── Estado de la llamada ───────────────────────────────────────
  void _alUnirse() {
    if (!mounted) return;
    _inicioLlamada ??= DateTime.now();
    setState(() => _fase = _Fase.enLlamada);

    // El micrófono lo toma primero Jitsi; el reconocimiento arranca un poco
    // después para no pelear por él.
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted && _fase == _Fase.enLlamada && _subtitulosActivos) _arrancarReconocimiento();
    });
    if (_minimizarAuto) {
      Future.delayed(const Duration(milliseconds: 2500), () {
        if (mounted && _fase == _Fase.enLlamada) VideoCallService.minimizar();
      });
    }
  }

  /// Guarda la llamada en el Historial (una sola vez, solo si llegó a conectar).
  void _registrarEnHistorial() {
    if (_registrada) return;
    final inicio = _inicioLlamada;
    final uid = _uid;
    if (inicio == null || uid == null) return;
    _registrada = true;
    HistorialService.registrarLlamada(
      uid,
      RegistroLlamada(
        conversacionId: widget.conversacionId,
        nombre: widget.otroUsuarioNombre,
        esGrupo: widget.esGrupo,
        entrante: widget.esEntrante,
        fechaMs: inicio.millisecondsSinceEpoch,
        duracionSeg: DateTime.now().difference(inicio).inSeconds,
      ),
    );
  }

  void _alTerminar() {
    _voz.cancelar();
    _registrarEnHistorial();
    if (!mounted) return;
    setState(() => _fase = _Fase.terminada);
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
    });
  }

  // ── Mis subtítulos: reconocer mi voz y mandarla ────────────────
  Future<void> _arrancarReconocimiento() async {
    final ok = await _voz.inicializar(alError: (m) {
      if (mounted) setState(() => _aviso = 'Reconocimiento de voz: $m');
    });
    if (!mounted) return;
    if (!ok) {
      setState(() => _aviso = 'El reconocimiento de voz no está disponible en este dispositivo. '
          'Verás los subtítulos de la otra persona, pero ella no verá los tuyos.');
      return;
    }
    await _voz.escuchar(idioma: _miIdioma, continuo: true, alTexto: _alHablar);
  }

  void _alHablar(String texto, bool esFinal) {
    if (!mounted) return;
    setState(() => _loQueDije = texto);
    if (!esFinal) return;
    // Solo frases terminadas: menos tráfico y subtítulos más legibles.
    VideoCallService.enviarTexto(jsonEncode({
      't': 'sub',
      'texto': texto,
      'idioma': _miIdioma,
      'ts': DateTime.now().millisecondsSinceEpoch,
    }));
  }

  // ── Subtítulos del otro: traducir y mostrar ────────────────────
  /// Devuelve el subtítulo si el mensaje es de Talkia; si no, null.
  Map<String, dynamic>? _decodificarSubtitulo(String mensaje) {
    try {
      final decodificado = jsonDecode(mensaje);
      if (decodificado is Map<String, dynamic> && decodificado['t'] == 'sub') {
        return decodificado;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _alRecibir(String senderId, String mensaje) async {
    if (!mounted) return;
    final d = _decodificarSubtitulo(mensaje);
    if (d == null) return;
    final texto = (d['texto'] ?? '').toString().trim();
    if (texto.isEmpty) return;
    final idiomaOrigen = (d['idioma'] ?? 'Español').toString();

    final secuencia = ++_secuenciaLlegada;
    final inicio = DateTime.now();
    String traducido;
    try {
      traducido = await TraduccionService.traducir(
        texto: texto,
        idiomaDestino: _miIdioma,
        idiomaOrigen: idiomaOrigen,
      );
    } catch (_) {
      traducido = texto; // mejor el original que ningún subtítulo
    }
    if (!mounted) return;

    // Si una frase más nueva ya se mostró, esta llegó tarde: se descarta.
    if (secuencia < _secuenciaMostrada) return;
    _secuenciaMostrada = secuencia;

    final ms = DateTime.now().difference(inicio).inMilliseconds;
    debugPrint('💬 Subtítulo traducido en $ms ms (objetivo total: 3000 ms)');
    setState(() {
      _subtitulo = traducido;
      _subtituloOriginal = texto;
      _ultimaTraduccionMs = ms;
    });

    _temporizadorLimpieza?.cancel();
    _temporizadorLimpieza = Timer(const Duration(seconds: 8), () {
      if (!mounted) return;
      setState(() {
        _subtitulo = '';
        _subtituloOriginal = '';
      });
    });
  }

  // ── Controles ──────────────────────────────────────────────────
  Future<void> _alternarSubtitulos(bool activar) async {
    setState(() => _subtitulosActivos = activar);
    if (!activar) {
      await _voz.detener();
    } else if (_fase == _Fase.enLlamada) {
      await _arrancarReconocimiento();
    }
  }

  Future<void> _colgar() async {
    _colgadoPorNosotros = true;
    _registrarEnHistorial();
    await VideoCallService.colgar();
    if (mounted && Navigator.canPop(context)) Navigator.pop(context);
  }

  @override
  void dispose() {
    _temporizadorLimpieza?.cancel();
    _voz.cancelar();
    _registrarEnHistorial();
    if (_fase == _Fase.enLlamada && !_colgadoPorNosotros) VideoCallService.colgar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final etiquetaFase = switch (_fase) {
      _Fase.preparando => 'Conectando…',
      _Fase.enLlamada => 'En llamada',
      _Fase.terminada => 'Llamada terminada',
    };

    return Scaffold(
      backgroundColor: const Color(0xFF121316),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121316),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(widget.esGrupo ? 'Llamada grupal · ${widget.otroUsuarioNombre}' : 'Llamada con ${widget.otroUsuarioNombre}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _fase == _Fase.enLlamada ? const Color(0xFFA5B4FC) : Colors.amber,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(etiquetaFase, style: const TextStyle(color: Colors.white70)),
                  const Spacer(),
                  if (_ultimaTraduccionMs != null)
                    Text('traducción $_ultimaTraduccionMs ms',
                        style: const TextStyle(color: Colors.white38, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Center(
                    child: _subtitulo.isEmpty
                        ? Text(
                            _subtitulosActivos
                                ? 'Los subtítulos de ${widget.otroUsuarioNombre} aparecerán aquí, traducidos a tu idioma.'
                                : 'Subtítulos desactivados.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white54, fontSize: 16),
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _subtitulo,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _subtituloOriginal,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white38, fontSize: 14),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
              if (_loQueDije.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('Tú: $_loQueDije',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white38, fontSize: 13)),
              ],
              if (_aviso != null) ...[
                const SizedBox(height: 10),
                Text(_aviso!, style: const TextStyle(color: Colors.amber, fontSize: 12)),
              ],
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: const Color(0xFFA5B4FC),
                title: const Text('Subtítulos', style: TextStyle(color: Colors.white)),
                subtitle: const Text('Envía tu voz traducida y muestra la del otro',
                    style: TextStyle(color: Colors.white38, fontSize: 12)),
                value: _subtitulosActivos,
                onChanged: _alternarSubtitulos,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: const Color(0xFFA5B4FC),
                title: const Text('Minimizar la llamada al entrar', style: TextStyle(color: Colors.white)),
                subtitle: const Text('Así ves los subtítulos aquí; toca la ventana flotante para volver al video',
                    style: TextStyle(color: Colors.white38, fontSize: 12)),
                value: _minimizarAuto,
                onChanged: (v) => setState(() => _minimizarAuto = v),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _fase == _Fase.terminada ? null : _colgar,
                icon: const Icon(Icons.call_end),
                label: const Text('Colgar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
