import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class AudioPlayerBubble extends StatefulWidget {
  final String audioUrl;
  final bool esPropio;

  const AudioPlayerBubble({
    super.key,
    required this.audioUrl,
    required this.esPropio,
  });

  @override
  State<AudioPlayerBubble> createState() => _AudioPlayerBubbleState();
}

class _AudioPlayerBubbleState extends State<AudioPlayerBubble> {
  final AudioPlayer _player = AudioPlayer();
  bool _reproduciendo = false;
  bool _cargando = false;
  bool _urlCargada = false;
  Duration _duracion = Duration.zero;
  Duration _posicion = Duration.zero;

  String _getFullUrl() {
    String url = widget.audioUrl;

    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }

    if (!kIsWeb && Platform.isAndroid) {
      return "http://127.0.0.1:3000$url";
    } else {
      return "http://localhost:3000$url";
    }
  }

  Future<void> _cargarMetadatosSiHaceFalta() async {
    if (_urlCargada) return;
    final fullUrl = _getFullUrl();
    if (fullUrl.isEmpty) return;

    try {
      setState(() => _cargando = true);
      final dur = await _player.setUrl(fullUrl);
      _urlCargada = true;
      if (mounted && dur != null) {
        setState(() => _duracion = dur);
      }
    } catch (e) {
      debugPrint("⚠️ No se pudo precargar duración del audio: $e");
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();

    _player.playerStateStream.listen((state) async {
      if (!mounted) return;

      if (state.processingState == ProcessingState.completed) {
        await _player.pause();
        await _player.seek(Duration.zero);
        if (mounted) {
          setState(() {
            _reproduciendo = false;
            _cargando = false;
            _posicion = Duration.zero;
          });
        }
        return;
      }

      setState(() {
        _reproduciendo = state.playing;
        _cargando = state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering;
      });
    });

    _player.durationStream.listen((d) {
      if (mounted && d != null) {
        setState(() => _duracion = d);
      }
    });

    _player.positionStream.listen((p) {
      if (!mounted) return;
      if (_duracion > Duration.zero && p >= _duracion) {
        setState(() => _posicion = _duracion);
      } else {
        setState(() => _posicion = p);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _cargarMetadatosSiHaceFalta();
    });
  }

  @override
  void didUpdateWidget(covariant AudioPlayerBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audioUrl != widget.audioUrl) {
      _urlCargada = false;
      _duracion = Duration.zero;
      _posicion = Duration.zero;
      _cargarMetadatosSiHaceFalta();
    }
  }

  Future<void> _togglePlay() async {
    if (_cargando) return;

    if (_reproduciendo) {
      await _player.pause();
      return;
    }

    try {
      if (!_urlCargada) {
        final fullUrl = _getFullUrl();
        debugPrint("🎵 Reproduciendo: $fullUrl");
        final dur = await _player.setUrl(fullUrl);
        _urlCargada = true;
        if (mounted && dur != null) {
          setState(() => _duracion = dur);
        }
      }

      if (_duracion > Duration.zero && _posicion >= _duracion) {
        await _player.seek(Duration.zero);
        if (mounted) setState(() => _posicion = Duration.zero);
      }

      await _player.play();
    } catch (e) {
      debugPrint("❌ Error al reproducir: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error al reproducir audio: $e")),
        );
      }
    }
  }

  String _formatear(Duration d) {
    final minutos = d.inMinutes.toString().padLeft(2, '0');
    final segundos = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutos:$segundos';
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.esPropio ? Colors.white : Colors.black87;

    return Container(
      width: 220,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: _cargando
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  )
                : Icon(
                    _reproduciendo ? Icons.pause : Icons.play_arrow,
                    color: color,
                  ),
            onPressed: _cargando ? null : _togglePlay,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                    activeTrackColor: color,
                    inactiveTrackColor: color.withOpacity(0.3),
                    thumbColor: color,
                    overlayShape: SliderComponentShape.noOverlay,
                  ),
                  child: Slider(
                    value: _duracion.inMilliseconds > 0
                        ? _posicion.inMilliseconds
                            .clamp(0, _duracion.inMilliseconds)
                            .toDouble()
                        : 0,
                    max: _duracion.inMilliseconds > 0
                        ? _duracion.inMilliseconds.toDouble()
                        : 1,
                    onChanged: _duracion.inMilliseconds > 0
                        ? (v) => _player.seek(Duration(milliseconds: v.toInt()))
                        : null,
                  ),
                ),
                Text(
                  _duracion.inMilliseconds > 0
                      ? "${_formatear(_posicion)} / ${_formatear(_duracion)}"
                      : "00:00 / 00:00",
                  style: TextStyle(
                    color: color.withOpacity(0.75),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}