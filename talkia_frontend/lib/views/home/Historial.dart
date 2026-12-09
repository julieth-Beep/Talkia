import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../data/models/Usuario_Model.dart';
import '../../data/services/HistorialService.dart';
import '../../data/services/Usuario_Service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/chat_viewmodel.dart';
import '../../widgets/url_helper.dart';
import '../llamadas/SubtitulosLlamadaView.dart';

/// Colores que usa la pestaña Historial. Se arman en InicioIngreso con la
/// misma paleta de la app, así el diseño no cambia.
class PaletaHistorial {
  final bool oscuro;
  final Color fondo;
  final Color tarjeta;
  final Color borde;
  final Color texto;
  final Color textoSuave;
  final Color acento;

  const PaletaHistorial({
    required this.oscuro,
    required this.fondo,
    required this.tarjeta,
    required this.borde,
    required this.texto,
    required this.textoSuave,
    required this.acento,
  });
}

/// Contenido de la pestaña "Historial": videollamadas (iniciar una nueva y
/// ver las recientes) y traducciones hechas en Inicio.
class HistorialContenido extends StatefulWidget {
  final PaletaHistorial paleta;

  /// true = pestaña "Llamadas" (videollamadas); false = pestaña "Historial"
  /// (traducciones).
  final bool soloLlamadas;
  const HistorialContenido({super.key, required this.paleta, this.soloLlamadas = false});

  @override
  State<HistorialContenido> createState() => _HistorialContenidoState();
}

class _HistorialContenidoState extends State<HistorialContenido> {
  late final int _seccion = widget.soloLlamadas ? 0 : 1; // 0 = Videollamadas, 1 = Traducciones
  bool _cargando = true;
  List<RegistroLlamada> _llamadas = [];
  List<RegistroTraduccion> _traducciones = [];
  List<UsuarioModel> _usuarios = [];
  String? _ocupado;

  PaletaHistorial get _p => widget.paleta;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final uid = context.read<AuthViewModel>().usuario?.id;
    if (uid == null) {
      if (mounted) setState(() => _cargando = false);
      return;
    }
    try {
      final llamadas = await HistorialService.llamadas(uid);
      final traducciones = await HistorialService.traducciones(uid);
      if (!mounted) return;
      setState(() {
        _llamadas = llamadas;
        _traducciones = traducciones;
        _cargando = false;
      });
    } catch (_) {
      if (mounted) setState(() => _cargando = false);
    }
    try {
      final usuarios = await UsuarioService.listarUsuarios(excluirId: uid);
      if (!mounted) return;
      setState(() => _usuarios = usuarios);
    } catch (e) {
      debugPrint('Historial: no se pudieron cargar los contactos: $e');
    }
  }

  // ── Llamar ────────────────────────────────────────────────────
  Future<void> _iniciar(String conversacionId, String nombre, bool esGrupo) async {
    try {
      await UsuarioService.notificarLlamada(conversacionId: conversacionId);
    } catch (e) {
      debugPrint('Aviso de llamada no enviado: $e');
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SubtitulosLlamadaView(
          conversacionId: conversacionId,
          otroUsuarioNombre: nombre,
          esGrupo: esGrupo,
        ),
      ),
    );
    if (mounted) _cargar();
  }

  Future<void> _llamarUsuario(UsuarioModel u) async {
    if (_ocupado != null || u.id == null) return;
    final uid = context.read<AuthViewModel>().usuario?.id;
    if (uid == null) return;
    final chatVM = context.read<ChatViewModel>();
    setState(() => _ocupado = u.id);
    try {
      final conv = await chatVM.obtenerOCrearConversacion(uid1: uid, uid2: u.id!);
      if (conv == null) throw Exception('No se pudo preparar la llamada');
      await _iniciar(conv.id, '${u.nombre} ${u.apellido}'.trim(), false);
    } catch (e) {
      _avisar('No se pudo iniciar la videollamada: $e');
    } finally {
      if (mounted) setState(() => _ocupado = null);
    }
  }

  Future<void> _volverALlamar(RegistroLlamada r) async {
    if (_ocupado != null || r.conversacionId.isEmpty) return;
    final clave = '${r.conversacionId}_${r.fechaMs}';
    setState(() => _ocupado = clave);
    try {
      await _iniciar(r.conversacionId, r.nombre, r.esGrupo);
    } catch (e) {
      _avisar('No se pudo iniciar la videollamada: $e');
    } finally {
      if (mounted) setState(() => _ocupado = null);
    }
  }

  // ── Acciones ──────────────────────────────────────────────────
  Future<void> _invitar() async {
    final usuario = context.read<AuthViewModel>().usuario;
    final alias = (usuario?.username.isNotEmpty ?? false) ? ' Búscame como @${usuario!.username}.' : '';
    await Clipboard.setData(ClipboardData(
      text: 'Te invito a Talkia, la aplicación de chat que traduce mensajes en tiempo real.$alias',
    ));
    _avisar('Invitación copiada. Ya puedes compartirla.');
  }

  Future<void> _borrar() async {
    final uid = context.read<AuthViewModel>().usuario?.id;
    if (uid == null) return;
    final esLlamadas = _seccion == 0;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(esLlamadas ? 'Borrar historial de llamadas' : 'Borrar historial de traducciones'),
        content: const Text('Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmar != true) return;
    if (esLlamadas) {
      await HistorialService.borrarLlamadas(uid);
    } else {
      await HistorialService.borrarTraducciones(uid);
    }
    if (mounted) _cargar();
  }

  void _avisar(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  // ── Formato ───────────────────────────────────────────────────
  String _fecha(int ms) {
    final f = DateTime.fromMillisecondsSinceEpoch(ms);
    final ahora = DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final dia = DateTime(f.year, f.month, f.day);
    final hora = '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';
    final diff = hoy.difference(dia).inDays;
    if (diff == 0) return 'Hoy, $hora';
    if (diff == 1) return 'Ayer, $hora';
    return '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year}, $hora';
  }

  String _duracion(int seg) {
    if (seg < 60) return '${seg}s';
    final m = seg ~/ 60;
    final s = seg % 60;
    if (m < 60) return '${m}m ${s.toString().padLeft(2, '0')}s';
    return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m';
  }

  // ── UI ────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 110, top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_cargando)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 60),
              child: Center(child: CircularProgressIndicator(color: _p.acento)),
            )
          else if (_seccion == 0)
            ..._seccionLlamadas()
          else
            ..._seccionTraducciones(),
        ],
      ),
    );
  }

  Widget _titulo(String texto, {Widget? accion}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              texto,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _p.texto),
            ),
          ),
          if (accion != null) accion,
        ],
      ),
    );
  }

  // ── Videollamadas ─────────────────────────────────────────────
  List<Widget> _seccionLlamadas() {
    return [
      _titulo('Nueva videollamada'),
      if (_usuarios.isEmpty)
        _tarjetaVacia(
          icono: Icons.person_add_alt_1_outlined,
          titulo: 'Aún no hay contactos',
          subtitulo: 'Invita a tus amigos a Talkia para llamarles con subtítulos traducidos.',
        )
      else
        SizedBox(
          height: 98,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _usuarios.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (_, i) => _contacto(_usuarios[i]),
          ),
        ),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _invitar,
          icon: Icon(Icons.person_add_outlined, size: 20, color: _p.acento),
          label: Text('Invitar amigos', style: TextStyle(color: _p.acento, fontWeight: FontWeight.w600)),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            side: BorderSide(color: _p.acento.withValues(alpha: 0.5)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
      const SizedBox(height: 28),
      _titulo(
        'Llamadas recientes',
        accion: _llamadas.isEmpty
            ? null
            : TextButton(
                onPressed: _borrar,
                child: Text('Borrar', style: TextStyle(color: _p.textoSuave)),
              ),
      ),
      if (_llamadas.isEmpty)
        _tarjetaVacia(
          icono: Icons.videocam_off_outlined,
          titulo: 'Sin videollamadas',
          subtitulo: 'Cuando llames o te llamen, aparecerán aquí.',
        )
      else
        ..._llamadas.map(_filaLlamada),
    ];
  }

  Widget _avatar(String nombre, String fotoUrl, double tam) {
    final url = UrlHelper.completar(fotoUrl);
    final inicial = nombre.isNotEmpty ? nombre[0].toUpperCase() : '?';
    return ClipOval(
      child: SizedBox(
        width: tam,
        height: tam,
        child: url.isNotEmpty
            ? Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _inicial(inicial))
            : _inicial(inicial),
      ),
    );
  }

  Widget _inicial(String letra) {
    return Container(
      alignment: Alignment.center,
      color: _p.acento.withValues(alpha: 0.15),
      child: Text(letra, style: TextStyle(color: _p.acento, fontWeight: FontWeight.w700, fontSize: 20)),
    );
  }

  Widget _contacto(UsuarioModel u) {
    final ocupado = _ocupado == u.id;
    return GestureDetector(
      onTap: ocupado ? null : () => _llamarUsuario(u),
      child: SizedBox(
        width: 72,
        child: Column(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                _avatar(u.nombre, u.fotoUrl, 58),
                if (ocupado)
                  SizedBox(
                    width: 58,
                    height: 58,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: _p.acento),
                  ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: _p.acento, shape: BoxShape.circle),
                    child: const Icon(Icons.videocam, size: 12, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              u.nombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _p.texto),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filaLlamada(RegistroLlamada r) {
    final clave = '${r.conversacionId}_${r.fechaMs}';
    final ocupado = _ocupado == clave;
    final color = r.entrante ? const Color(0xFF22C55E) : _p.acento;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: _p.tarjeta,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _p.borde.withValues(alpha: 0.5)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
          child: Icon(
            r.esGrupo
                ? Icons.groups_outlined
                : (r.entrante ? Icons.call_received : Icons.call_made),
            color: color,
            size: 22,
          ),
        ),
        title: Text(
          r.nombre,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w600, color: _p.texto),
        ),
        subtitle: Text(
          '${r.entrante ? 'Entrante' : 'Saliente'} · ${_duracion(r.duracionSeg)} · ${_fecha(r.fechaMs)}',
          style: TextStyle(fontSize: 12, color: _p.textoSuave),
        ),
        trailing: ocupado
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: _p.acento),
              )
            : IconButton(
                tooltip: 'Volver a llamar',
                icon: Icon(Icons.videocam_outlined, color: _p.acento),
                onPressed: () => _volverALlamar(r),
              ),
      ),
    );
  }

  // ── Traducciones ──────────────────────────────────────────────
  List<Widget> _seccionTraducciones() {
    return [
      _titulo(
        'Traducciones recientes',
        accion: _traducciones.isEmpty
            ? null
            : TextButton(
                onPressed: _borrar,
                child: Text('Borrar', style: TextStyle(color: _p.textoSuave)),
              ),
      ),
      if (_traducciones.isEmpty)
        _tarjetaVacia(
          icono: Icons.translate,
          titulo: 'Sin traducciones',
          subtitulo: 'Lo que traduzcas en Inicio se guardará aquí.',
        )
      else
        ..._traducciones.map(_filaTraduccion),
    ];
  }

  Widget _filaTraduccion(RegistroTraduccion t) {
    return GestureDetector(
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: t.textoTraducido));
        _avisar('Traducción copiada');
      },
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _p.tarjeta,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _p.borde.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${t.idiomaOrigen} → ${t.idiomaDestino}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _p.acento),
                  ),
                ),
                Text(_fecha(t.fechaMs), style: TextStyle(fontSize: 11, color: _p.textoSuave)),
              ],
            ),
            const SizedBox(height: 8),
            Text(t.textoOrigen,
                maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: _p.textoSuave)),
            const SizedBox(height: 6),
            Text(t.textoTraducido,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _p.texto)),
          ],
        ),
      ),
    );
  }

  Widget _tarjetaVacia({required IconData icono, required String titulo, required String subtitulo}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: _p.tarjeta,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _p.borde.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Icon(icono, size: 36, color: _p.textoSuave),
          const SizedBox(height: 10),
          Text(titulo, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _p.texto)),
          const SizedBox(height: 4),
          Text(subtitulo,
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: _p.textoSuave)),
        ],
      ),
    );
  }
}