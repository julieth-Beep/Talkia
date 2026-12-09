import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../data/models/Mensaje_Model.dart';
import '../data/models/Conversacion_Model.dart';
import '../data/services/Chat_Service.dart';

class ChatViewModel extends ChangeNotifier {
  bool _isLoading = false;
  String? _errorMessage;
  List<MensajeModel> _mensajes = [];
  List<ConversacionModel> _conversaciones = [];
  Timer? _pollingTimer;
  String? _conversacionEscuchada;
  String? _userIdActual;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<MensajeModel> get mensajes => _mensajes;
  List<ConversacionModel> get conversaciones => _conversaciones;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> enviarMensaje({
    required String conversacionId,
    required String remitenteId,
    required String texto,
  }) async {
    if (texto.trim().isEmpty) return false;

    try {
      await ChatService.enviarMensaje(
        conversacionId: conversacionId,
        remitenteId: remitenteId,
        texto: texto.trim(),
      );
      await _cargarMensajes(conversacionId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  void iniciarEscuchaMensajes(String conversacionId, {String? userId}) {
    _conversacionEscuchada = conversacionId;
    _userIdActual = userId ?? _userIdActual;
    _cargarMensajes(conversacionId);

    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _cargarMensajes(conversacionId);
    });
  }

  Future<void> _cargarMensajes(String conversacionId) async {
    try {
      final nuevos = await ChatService.obtenerMensajes(
        conversacionId,
        userId: _userIdActual,
      );

      if (_hayCambios(nuevos)) {
        _mensajes = nuevos;
        notifyListeners();
      }
    } catch (e) {
      final errorStr = e.toString();
      if (errorStr.contains('RESOURCE_EXHAUSTED') ||
          errorStr.contains('Quota exceeded')) {
        debugPrint("🚫 Cuota de Firestore agotada. Polling pausado.");
        _errorMessage = "Límite de uso diario alcanzado. Intenta mañana.";
        notifyListeners();
        detenerEscuchaMensajes();
      } else {
        debugPrint("Error en polling de mensajes: $e");
      }
    }
  }

  bool _hayCambios(List<MensajeModel> nuevos) {
    if (nuevos.length != _mensajes.length) return true;
    if (nuevos.isEmpty && _mensajes.isEmpty) return false;
    if (nuevos.isEmpty || _mensajes.isEmpty) return true;
    return nuevos.last.id != _mensajes.last.id;
  }

  void detenerEscuchaMensajes() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _conversacionEscuchada = null;
  }

  Future<ConversacionModel?> obtenerOCrearConversacion({
    required String uid1,
    required String uid2,
  }) async {
    _setLoading(true);
    try {
      final conversacion = await ChatService.obtenerOCrearConversacion(
        uid1: uid1,
        uid2: uid2,
      );
      _setLoading(false);
      return conversacion;
    } catch (e) {
      _setError(e.toString().replaceFirst('Exception: ', ''));
      return null;
    }
  }

  Future<void> cargarConversaciones(String uid) async {
    _setLoading(true);
    try {
      _conversaciones = await ChatService.obtenerConversaciones(uid);
      _setLoading(false);
    } catch (e) {
      _setError(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> marcarComoLeidos({
    required String conversacionId,
    required String userId,
  }) async {
    await ChatService.marcarComoLeidos(
      conversacionId: conversacionId,
      userId: userId,
    );
  }

  String obtenerTextoTraducido(MensajeModel mensaje, String idiomaUsuario) {
    return mensaje.textoTraducido[idiomaUsuario] ?? mensaje.textoOriginal ?? "";
  }

  bool esMensajePropio(MensajeModel mensaje, String userId) {
    return mensaje.remitenteId == userId;
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String message) {
    _isLoading = false;
    _errorMessage = message;
    notifyListeners();
  }

  @override
  void dispose() {
    detenerEscuchaMensajes();
    super.dispose();
  }

  Future<bool> enviarMensajeAudio({
    required String conversacionId,
    required String remitenteId,
    required File archivoAudio,
  }) async {
    try {
      await ChatService.enviarMensajeAudio(
        conversacionId: conversacionId,
        remitenteId: remitenteId,
        archivoAudio: archivoAudio,
      );
      await _cargarMensajes(conversacionId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> enviarMensajeAudioBytes({
    required String conversacionId,
    required String remitenteId,
    required Uint8List audioBytes,
    required String nombreArchivo,
  }) async {
    try {
      await ChatService.enviarMensajeAudioBytes(
        conversacionId: conversacionId,
        remitenteId: remitenteId,
        audioBytes: audioBytes,
        nombreArchivo: nombreArchivo,
      );
      await _cargarMensajes(conversacionId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

    Future<ConversacionModel?> crearGrupo({
    required String creadorId,
    required String nombre,
    required List<String> participantes,
    Uint8List? fotoBytes,
    String? nombreArchivoFoto,
  }) async {
    _setLoading(true);
    try {
      final grupo = await ChatService.crearGrupo(
        nombre: nombre,
        creadorId: creadorId,
        participantes: participantes,
        fotoBytes: fotoBytes,
        nombreArchivoFoto: nombreArchivoFoto,
      );
      _setLoading(false);
      return grupo;
    } catch (e) {
      _setError(e.toString().replaceFirst('Exception: ', ''));
      return null;
    }
  }

  // Ahora devuelve el grupo actualizado (o null si falló)
  Future<ConversacionModel?> editarGrupo({
    required String conversacionId,
    String? nombre,
    Uint8List? fotoBytes,
    String? nombreArchivoFoto,
  }) async {
    try {
      return await ChatService.editarGrupo(
        conversacionId: conversacionId,
        nombre: nombre,
        fotoBytes: fotoBytes,
        nombreArchivoFoto: nombreArchivoFoto,
      );
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<bool> eliminarMensaje(
    String mensajeId,
    String userId,
    bool paraTodos,
  ) async {
    try {
      await ChatService.eliminarMensaje(mensajeId, userId, paraTodos);
      _mensajes.removeWhere((m) => m.id == mensajeId);
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = "Error al eliminar: $e";
      notifyListeners();
      return false;
    }
  }

  Future<bool> vaciarConversacion(
    String conversacionId, {
    String? userId,
  }) async {
    try {
      await ChatService.vaciarConversacion(conversacionId, userId: userId);
      _mensajes = [];
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = "Error al vaciar: $e";
      notifyListeners();
      return false;
    }
  }

  final Set<String> _transcribiendoIds = {};

  bool estaTranscribiendo(String? mensajeId) {
    if (mensajeId == null) return false;
    return _transcribiendoIds.contains(mensajeId);
  }

  Future<void> transcribirAudio({
    required String mensajeId,
    required String userId,
  }) async {
    if (_transcribiendoIds.contains(mensajeId)) return;
    _transcribiendoIds.add(mensajeId);
    notifyListeners();

    try {
      final actualizado = await ChatService.transcribirMensajeAudio(
        mensajeId: mensajeId,
        userId: userId,
      );
      final idx = _mensajes.indexWhere((m) => m.id == mensajeId);
      if (idx != -1) {
        _mensajes[idx] = actualizado;
        notifyListeners();
      }
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    } finally {
      _transcribiendoIds.remove(mensajeId);
      notifyListeners();
    }
  }

  
  Future<bool> agregarParticipanteGrupo({
    required String conversacionId,
    required String uid,
  }) async {
    try {
      await ChatService.agregarParticipanteGrupo(
        conversacionId: conversacionId,
        uid: uid,
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> eliminarParticipanteGrupo({
    required String conversacionId,
    required String uid,
  }) async {
    try {
      await ChatService.eliminarParticipanteGrupo(
        conversacionId: conversacionId,
        uid: uid,
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }
}
