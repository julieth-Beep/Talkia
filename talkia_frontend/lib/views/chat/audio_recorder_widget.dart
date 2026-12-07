import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class AudioRecorderButton extends StatefulWidget {
  final Function(File archivoAudio)? onAudioListo;
  final void Function({
    required Uint8List bytes,
    required String nombreArchivo,
    File? archivoLocal,
  })? onAudioBytesListo;
  final ValueChanged<bool>? onGrabandoChanged;
  final Color? accentColor;

  const AudioRecorderButton({
    super.key,
    this.onAudioListo,
    this.onAudioBytesListo,
    this.onGrabandoChanged,
    this.accentColor,
  });

  @override
  State<AudioRecorderButton> createState() => _AudioRecorderButtonState();
}

class _AudioRecorderButtonState extends State<AudioRecorderButton> {
  final AudioRecorder _recorder = AudioRecorder();
  bool _grabando = false;
  Duration _duracion = Duration.zero;
  Timer? _timer;

  void _actualizarGrabando(bool valor) {
    if (_grabando == valor) return;
    setState(() => _grabando = valor);
    widget.onGrabandoChanged?.call(valor);
  }

  void _iniciarTimer() {
    _timer?.cancel();
    setState(() => _duracion = Duration.zero);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _grabando) {
        setState(() => _duracion += const Duration(seconds: 1));
      }
    });
  }

  Future<void> _iniciarGrabacion() async {
    if (_grabando) return;

    // Activa la vista de grabación en el primer clic sin esperar al permiso
    _actualizarGrabando(true);
    _iniciarTimer();

    try {
      final tienePermiso = await _recorder.hasPermission();
      if (!tienePermiso) {
        _timer?.cancel();
        _actualizarGrabando(false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Se necesita permiso de micrófono')),
          );
        }
        return;
      }

      if (!mounted || !_grabando) return;

      if (kIsWeb) {
        await _recorder.start(
          const RecordConfig(encoder: AudioEncoder.opus),
          path: 'nota_voz.webm',
        );
      } else {
        final tempDir = await getTemporaryDirectory();
        // ✅ FORMATO CORRECTO: .m4a con encoder AAC
        final path =
            '${tempDir.path}/nota_voz_${DateTime.now().millisecondsSinceEpoch}.m4a';

        await _recorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: path,
        );
      }
    } catch (e) {
      debugPrint('❌ Error al iniciar grabación: $e');
      _timer?.cancel();
      _actualizarGrabando(false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo acceder al micrófono: $e')),
        );
      }
    }
  }

  Future<void> _detenerYEnviar() async {
    _timer?.cancel();
    String? path;
    try {
      path = await _recorder.stop();
    } catch (_) {}
    setState(() => _duracion = Duration.zero);
    _actualizarGrabando(false);

    if (path == null) return;

    try {
      if (kIsWeb) {
        final resp = await http.get(Uri.parse(path));
        if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
          widget.onAudioBytesListo?.call(
            bytes: resp.bodyBytes,
            nombreArchivo:
                'nota_voz_${DateTime.now().millisecondsSinceEpoch}.webm',
          );
        }
      } else {
        final file = File(path);
        widget.onAudioListo?.call(file);
        if (widget.onAudioBytesListo != null) {
          final bytes = await file.readAsBytes();
          widget.onAudioBytesListo!(
            bytes: bytes,
            nombreArchivo:
                'nota_voz_${DateTime.now().millisecondsSinceEpoch}.m4a',
            archivoLocal: file,
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Error al preparar audio: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al procesar el audio: $e')),
        );
      }
    }
  }

  Future<void> _cancelar() async {
    _timer?.cancel();
    try {
      await _recorder.stop();
    } catch (_) {}
    setState(() => _duracion = Duration.zero);
    _actualizarGrabando(false);
  }

  String _formatearDuracion(Duration d) {
    final minutos = d.inMinutes.toString().padLeft(2, '0');
    final segundos = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutos:$segundos';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fillColor = isDark ? const Color(0xFF23252E) : Colors.grey.shade100;
    final textColor = isDark ? const Color(0xFFE6E1E9) : const Color(0xFF1A1A1C);
    final sendColor = widget.accentColor ?? const Color(0xFF006677);

    if (_grabando) {
      return SizedBox(
        height: 46,
        child: Row(
          children: [
            Expanded(
              child: Container(
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.red,
                        size: 22,
                      ),
                      tooltip: 'Cancelar',
                      onPressed: _cancelar,
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.fiber_manual_record,
                      color: Colors.red,
                      size: 12,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatearDuracion(_duracion),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: textColor,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Grabando...',
                      style: TextStyle(
                        fontSize: 12,
                        color: textColor.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 46,
              height: 46,
              child: Material(
                color: sendColor,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _detenerYEnviar,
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
      );
    }

    return SizedBox(
      width: 46,
      height: 46,
      child: Material(
        color: sendColor,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _iniciarGrabacion,
          child: const Icon(
            Icons.mic,
            color: Colors.white,
            size: 22,
          ),
        ),
      ),
    );
  }
}