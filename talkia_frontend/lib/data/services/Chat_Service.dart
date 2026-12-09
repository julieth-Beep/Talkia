import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../models/Mensaje_Model.dart';
import '../models/Conversacion_Model.dart';
import 'Usuario_Service.dart';

class ChatService {

  // ==========================================
  // CONFIGURACIÓN DEL SERVIDOR
  // ==========================================

  static String get baseUrl {
    if (kIsWeb) {
      return "http://localhost:3000/api/chat";
    } else if (Platform.isAndroid) {
      return "http://10.0.2.2:3000/api/chat";
    } else {
      return "http://localhost:3000/api/chat";
    }
  }

  static String get audioBaseUrl {
    if (kIsWeb) {
      return "http://localhost:3000";
    } else if (Platform.isAndroid) {
      return "http://10.0.2.2:3000";
    } else {
      return "http://localhost:3000";
    }
  }

  // ==========================================
  // AUTENTICACIÓN JWT
  // ==========================================

  static Future<Map<String, String>> _headersAuth({
    bool json = true,
  }) async {
    final token = await UsuarioService.obtenerToken();

    if (token == null || token.isEmpty) {
      throw Exception(
        "No hay una sesión activa. Inicia sesión nuevamente.",
      );
    }

    return {
      "Authorization": "Bearer $token",
      if (json) "Content-Type": "application/json",
      "Accept": "application/json",
    };
  }

  // ==========================================
  // PROCESAR RESPUESTAS DEL BACKEND
  // ==========================================

  static dynamic _procesarRespuesta(
    http.Response response, {
    required int codigoEsperado,
    required String mensajeError,
  }) {
    dynamic data;

    try {
      data = jsonDecode(
        utf8.decode(response.bodyBytes),
      );
    } catch (_) {
      data = null;
    }

    if (response.statusCode == codigoEsperado) {
      return data;
    }

    if (response.statusCode == 401) {
      throw Exception(
        "Tu sesión ha expirado. Inicia sesión nuevamente.",
      );
    }

    if (response.statusCode == 503) {
      throw Exception(
        data is Map
            ? data["error"] ?? "Servicio temporalmente no disponible."
            : "Servicio temporalmente no disponible.",
      );
    }

    throw Exception(
      data is Map
          ? data["error"] ?? mensajeError
          : "$mensajeError (${response.statusCode})",
    );
  }

  // ==========================================
  // CORREGIR URL DE AUDIO
  // ==========================================

  static MensajeModel _convertirMensaje(
    Map<String, dynamic> data,
  ) {
    final mensaje = Map<String, dynamic>.from(data);

    final audioUrl = mensaje["audioUrl"];

    if (audioUrl is String &&
        audioUrl.startsWith("/")) {
      mensaje["audioUrl"] = "$audioBaseUrl$audioUrl";
    }

    return MensajeModel.fromJson(mensaje);
  }

  // ==========================================
  // ENVIAR MENSAJE DE TEXTO
  // ==========================================

  static Future<MensajeModel> enviarMensaje({
    required String conversacionId,
    required String remitenteId,
    required String texto,
  }) async {
    if (texto.trim().isEmpty) {
      throw Exception("El mensaje está vacío.");
    }

    final response = await http.post(
      Uri.parse("$baseUrl/mensaje"),
      headers: await _headersAuth(),
      body: jsonEncode({
        "conversacionId": conversacionId,
        "remitenteId": remitenteId,
        "texto": texto.trim(),
      }),
    ).timeout(const Duration(seconds: 90));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 201,
      mensajeError: "Error al enviar mensaje",
    );

    return _convertirMensaje(
      Map<String, dynamic>.from(data),
    );
  }

  // ==========================================
  // OBTENER MENSAJES
  // ==========================================

  static Future<List<MensajeModel>> obtenerMensajes(
    String conversacionId, {
    int limit = 50,
    String? userId,
    DateTime? antes,
  }) async {
    final uri = Uri.parse(
      "$baseUrl/mensajes/$conversacionId",
    ).replace(
      queryParameters: {
        "limit": limit.toString(),
        if (userId != null && userId.isNotEmpty) "userId": userId,
        if (antes != null)
          "antes": antes.toUtc().toIso8601String(),
      },
    );

    final response = await http.get(
      uri,
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al obtener mensajes",
    );

    if (data is! List) {
      throw Exception(
        "Respuesta de mensajes inválida.",
      );
    }

    final mensajes = data.map((m) {
      return _convertirMensaje(
        Map<String, dynamic>.from(m),
      );
    }).toList();

    mensajes.sort(
      (a, b) => a.fecha.compareTo(b.fecha),
    );

    return mensajes;
  }

  // ==========================================
  // OBTENER O CREAR CONVERSACIÓN
  // ==========================================

  static Future<ConversacionModel>
      obtenerOCrearConversacion({
    required String uid1,
    required String uid2,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/conversacion"),
      headers: await _headersAuth(),
      body: jsonEncode({
        "uid1": uid1,
        "uid2": uid2,
      }),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al crear conversación",
    );

    return ConversacionModel.fromJson(
      Map<String, dynamic>.from(data),
    );
  }

  // ==========================================
  // OBTENER CONVERSACIONES
  // ==========================================

  static Future<List<ConversacionModel>>
      obtenerConversaciones(String uid) async {
    final response = await http.get(
      Uri.parse("$baseUrl/conversaciones/$uid"),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al obtener conversaciones",
    );

    if (data is! List) {
      throw Exception(
        "Respuesta de conversaciones inválida.",
      );
    }

    final conversaciones = data.map((c) {
      return ConversacionModel.fromJson(
        Map<String, dynamic>.from(c),
      );
    }).toList();

    conversaciones.sort(
      (a, b) => b.fechaActualizacion.compareTo(
        a.fechaActualizacion,
      ),
    );

    return conversaciones;
  }

  // ==========================================
  // MARCAR MENSAJES COMO LEÍDOS
  // ==========================================

  static Future<void> marcarComoLeidos({
    required String conversacionId,
    required String userId,
  }) async {
    final response = await http.patch(
      Uri.parse(
        "$baseUrl/mensajes/$conversacionId/leer",
      ),
      headers: await _headersAuth(),
      body: jsonEncode({
        "userId": userId,
      }),
    ).timeout(const Duration(seconds: 30));

    // Ya no se ocultan los errores de lectura.
    _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al marcar mensajes como leídos",
    );
  }

  // ==========================================
  // TOTAL DE MENSAJES NO LEÍDOS
  // ==========================================

  static Future<int> obtenerTotalNoLeidos() async {
    final response = await http.get(
      Uri.parse("$baseUrl/no-leidos"),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al obtener mensajes pendientes",
    );

    if (data is! Map) {
      throw Exception(
        "Respuesta de mensajes pendientes inválida.",
      );
    }

    final total = data["total"];

    if (total is num) {
      return total.toInt();
    }

    return int.tryParse(
      total?.toString() ?? "0",
    ) ?? 0;
  }

  // ==========================================
  // PROCESAR ENVÍO DE AUDIO
  // ==========================================

  static Future<MensajeModel> _enviarAudioRequest(
    http.MultipartRequest request,
  ) async {
    request.headers.addAll(
      await _headersAuth(json: false),
    );

    final streamedResponse = await request.send()
        .timeout(const Duration(seconds: 120));

    final response = await http.Response
        .fromStream(streamedResponse)
        .timeout(const Duration(seconds: 120));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 201,
      mensajeError: "Error al enviar audio",
    );

    return _convertirMensaje(
      Map<String, dynamic>.from(data),
    );
  }

  // ==========================================
  // ENVIAR AUDIO DESDE ANDROID / MÓVIL
  // ==========================================

  static Future<MensajeModel> enviarMensajeAudio({
    required String conversacionId,
    required String remitenteId,
    required File archivoAudio,
  }) async {
    final request = http.MultipartRequest(
      "POST",
      Uri.parse("$baseUrl/mensaje-audio"),
    );

    request.fields["conversacionId"] =
        conversacionId;

    request.fields["remitenteId"] =
        remitenteId;

    request.files.add(
      await http.MultipartFile.fromPath(
        "audio",
        archivoAudio.path,
      ),
    );

    return _enviarAudioRequest(request);
  }

  // ==========================================
  // ENVIAR AUDIO DESDE WEB
  // ==========================================

  static Future<MensajeModel>
      enviarMensajeAudioBytes({
    required String conversacionId,
    required String remitenteId,
    required Uint8List audioBytes,
    required String nombreArchivo,
  }) async {
    if (audioBytes.isEmpty) {
      throw Exception(
        "El archivo de audio está vacío.",
      );
    }

    final request = http.MultipartRequest(
      "POST",
      Uri.parse("$baseUrl/mensaje-audio"),
    );

    request.fields["conversacionId"] =
        conversacionId;

    request.fields["remitenteId"] =
        remitenteId;

    request.files.add(
      http.MultipartFile.fromBytes(
        "audio",
        audioBytes,
        filename: nombreArchivo,
      ),
    );

    return _enviarAudioRequest(request);
  }

  // ==========================================
  // TRANSCRIBIR Y TRADUCIR AUDIO
  // ==========================================

  static Future<MensajeModel>
      transcribirMensajeAudio({
    required String mensajeId,
    required String userId,
  }) async {
    final response = await http.post(
      Uri.parse(
        "$baseUrl/mensaje/$mensajeId/transcribir",
      ),
      headers: await _headersAuth(),
      body: jsonEncode({
        "userId": userId,
      }),
    ).timeout(const Duration(seconds: 180));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al transcribir audio",
    );

    return _convertirMensaje(
      Map<String, dynamic>.from(data),
    );
  }

  // ==========================================
  // CREAR GRUPO (con soporte para foto)
  // ==========================================

  static Future<ConversacionModel> crearGrupo({
    required String nombre,
    required String creadorId,
    required List<String> participantes,
    Uint8List? fotoBytes,
    String? nombreArchivoFoto,
  }) async {
    // Con foto: multipart
    if (fotoBytes != null && nombreArchivoFoto != null) {
      final request = http.MultipartRequest(
        "POST",
        Uri.parse("$baseUrl/grupo"),
      );
      request.headers.addAll(await _headersAuth(json: false));
      request.fields["nombre"] = nombre.trim();
      request.fields["creadorId"] = creadorId;
      request.fields["participantes"] = jsonEncode(participantes);
      request.files.add(
        http.MultipartFile.fromBytes(
          "foto",
          fotoBytes,
          filename: nombreArchivoFoto,
        ),
      );

      final streamed = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamed);
      final data = _procesarRespuesta(
        response,
        codigoEsperado: 201,
        mensajeError: "Error al crear el grupo",
      );

      return ConversacionModel.fromJson(Map<String, dynamic>.from(data));
    }

    // Sin foto: JSON
    final response = await http.post(
      Uri.parse("$baseUrl/grupo"),
      headers: await _headersAuth(),
      body: jsonEncode({
        "nombre": nombre.trim(),
        "creadorId": creadorId,
        "participantes": participantes,
      }),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 201,
      mensajeError: "Error al crear el grupo",
    );

    return ConversacionModel.fromJson(
      Map<String, dynamic>.from(data),
    );
  }

  // ==========================================
  // OBTENER PARTICIPANTES DE UN GRUPO
  // ==========================================

  static Future<List<Map<String, dynamic>>>
      obtenerParticipantes(
    String conversacionId,
  ) async {
    final response = await http.get(
      Uri.parse(
        "$baseUrl/participantes/$conversacionId",
      ),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al obtener participantes",
    );

    if (data is! List) {
      throw Exception(
        "Respuesta de participantes inválida.",
      );
    }

    return data.map((participante) {
      return Map<String, dynamic>.from(
        participante,
      );
    }).toList();
  }

  // ==========================================
  // ELIMINAR CONVERSACIÓN VACÍA
  // ==========================================

  static Future<void>
      eliminarConversacionSiEstaVacia(
    String conversacionId,
  ) async {
    final response = await http.delete(
      Uri.parse(
        "$baseUrl/conversacion/$conversacionId/vacia",
      ),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    // Si ya no existe, no es necesario eliminarla.
    if (response.statusCode == 404) {
      return;
    }

    _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al verificar conversación",
    );
  }

  // ==========================================
  // VACIAR CONVERSACIÓN
  // ==========================================

  static Future<void> vaciarConversacion(
    String conversacionId, {
    String? userId,
  }) async {
    final response = await http.delete(
      Uri.parse(
        "$baseUrl/conversacion/$conversacionId/mensajes",
      ),
      headers: await _headersAuth(),
      body: userId != null ? jsonEncode({"userId": userId}) : null,
    ).timeout(const Duration(seconds: 60));

    _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al vaciar conversación",
    );
  }

  // ==========================================
  // ELIMINAR MENSAJE
  // ==========================================

  static Future<void> eliminarMensaje(
    String mensajeId,
    String userId,
    bool paraTodos,
  ) async {
    final response = await http.delete(
      Uri.parse("$baseUrl/mensaje/$mensajeId"),
      headers: await _headersAuth(),
      body: jsonEncode({
        "userId": userId,
        "paraTodos": paraTodos,
      }),
    ).timeout(const Duration(seconds: 30));

    _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al eliminar mensaje",
    );
  }

  // ==========================================
  // EDITAR GRUPO (con soporte para foto)
  // ==========================================

  static Future<ConversacionModel> editarGrupo({
    required String conversacionId,
    String? nombre,
    Uint8List? fotoBytes,
    String? nombreArchivoFoto,
  }) async {
    final request = http.MultipartRequest(
      "PATCH",
      Uri.parse("$baseUrl/grupo/$conversacionId"),
    );
    request.headers.addAll(await _headersAuth(json: false));

    if (nombre != null && nombre.trim().isNotEmpty) {
      request.fields["nombre"] = nombre.trim();
    }

    if (fotoBytes != null && nombreArchivoFoto != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          "foto",
          fotoBytes,
          filename: nombreArchivoFoto,
        ),
      );
    }

    final streamed = await request.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al editar el grupo",
    );

    return ConversacionModel.fromJson(Map<String, dynamic>.from(data));
  }

  // ==========================================
  // AGREGAR PARTICIPANTE AL GRUPO
  // ==========================================

  static Future<void> agregarParticipanteGrupo({
    required String conversacionId,
    required String uid,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/grupo/$conversacionId/participante"),
      headers: await _headersAuth(),
      body: jsonEncode({"uid": uid}),
    ).timeout(const Duration(seconds: 30));

    _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al agregar participante",
    );
  }

  // ==========================================
  // ELIMINAR PARTICIPANTE DEL GRUPO
  // ==========================================

  static Future<void> eliminarParticipanteGrupo({
    required String conversacionId,
    required String uid,
  }) async {
    final response = await http.delete(
      Uri.parse("$baseUrl/grupo/$conversacionId/participante/$uid"),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al eliminar participante",
    );
  }
}