import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../core/idiomas_voz.dart';

/// Reconocimiento de voz (voz → texto) EN EL DISPOSITIVO, sin API ni costo
/// (paquete speech_to_text). Es la base de los subtítulos de la videollamada
/// (TAL-14). No usa el backend de voz: el texto sale directo del teléfono, por
/// eso llega rápido (TAL-22).
///
/// Con `continuo: true` no se detiene al terminar cada frase: se reinicia solo
/// (los reconocedores del sistema cortan tras un silencio).
class ReconocimientoVozService {
  final SpeechToText _stt = SpeechToText();
  bool _disponible = false;
  bool _continuo = false;
  String _locale = 'es_ES';
  void Function(String texto, bool esFinal)? _alTexto;
  void Function(String mensaje)? _alError;

  String _ultimoFinal = '';
  DateTime _ultimoFinalHora = DateTime.fromMillisecondsSinceEpoch(0);

  bool get disponible => _disponible;
  bool get escuchando => _stt.isListening;

  Future<bool> inicializar({void Function(String mensaje)? alError}) async {
    _alError = alError;
    if (_disponible) return true;
    try {
      _disponible = await _stt.initialize(onStatus: _alEstado, onError: _alErrorInterno);
    } catch (e) {
      debugPrint('🎙️ speech_to_text no pudo iniciar: $e');
      _disponible = false;
    }
    return _disponible;
  }

  Future<void> escuchar({
    required String idioma,
    required void Function(String texto, bool esFinal) alTexto,
    bool continuo = false,
  }) async {
    if (!_disponible) return;
    _continuo = continuo;
    _locale = codigoStt(idioma);
    _alTexto = alTexto;
    await _arrancar();
  }

  Future<void> _arrancar() async {
    if (!_disponible || _stt.isListening) return;
    try {
      await _stt.listen(
        onResult: _alResultado,
        listenOptions: SpeechListenOptions(
          localeId: _locale,
          pauseFor: const Duration(seconds: 2),
          listenFor: const Duration(minutes: 1),
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
        ),
      );
    } catch (e) {
      debugPrint('🎙️ Error al escuchar: $e');
    }
  }

  void _alResultado(SpeechRecognitionResult r) {
    final texto = r.recognizedWords.trim();
    if (texto.isEmpty) return;
    if (r.finalResult) {
      // Algunos Android entregan el resultado final dos veces: se ignora el duplicado.
      final ahora = DateTime.now();
      if (texto == _ultimoFinal && ahora.difference(_ultimoFinalHora).inMilliseconds < 1200) return;
      _ultimoFinal = texto;
      _ultimoFinalHora = ahora;
    }
    _alTexto?.call(texto, r.finalResult);
  }

  void _alEstado(String estado) {
    if (_continuo && (estado == 'done' || estado == 'notListening')) {
      Future.delayed(const Duration(milliseconds: 250), _arrancar);
    }
  }

  void _alErrorInterno(SpeechRecognitionError e) {
    // "no_match" y "speech_timeout" son normales (silencio).
    final normal = e.errorMsg == 'error_no_match' || e.errorMsg == 'error_speech_timeout';
    if (!normal) {
      debugPrint('🎙️ Error de reconocimiento: ${e.errorMsg}');
      _alError?.call(e.errorMsg);
    }
    if (_continuo) Future.delayed(Duration(milliseconds: normal ? 250 : 1500), _arrancar);
  }

  Future<void> detener() async {
    _continuo = false;
    try {
      await _stt.stop();
    } catch (_) {}
  }

  Future<void> cancelar() async {
    _continuo = false;
    try {
      await _stt.cancel();
    } catch (_) {}
  }
}
