import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import '../models/Mensaje_Model.dart';
import '../models/Conversacion_Model.dart';
import 'dart:io';
import 'dart:typed_data';

class ChatService {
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

  static Future<MensajeModel> enviarMensaje({
    required String conversacionId,
    required String remitenteId,
    required String texto,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/mensaje"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "conversacionId": conversacionId,
        "remitenteId": remitenteId,
        "texto": texto,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 201) {
      return MensajeModel.fromJson(data);
    } else {
      throw Exception(data["error"] ?? "Error al enviar mensaje");
    }
  }

  static Future<List<MensajeModel>> obtenerMensajes(
    String conversacionId, {
    int limit = 50,
    String? userId,
  }) async {
    final uid = (userId != null && userId.isNotEmpty) ? "&userId=$userId" : "";
    final response = await http.get(
      Uri.parse("$baseUrl/mensajes/$conversacionId?limit=$limit$uid"),
    );

    var data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      for (var mensaje in data) {
        if (mensaje['audioUrl'] != null) {
          String audioUrl = mensaje['audioUrl'];
          if (audioUrl.startsWith('/')) {
            mensaje['audioUrl'] = "$audioBaseUrl$audioUrl";
          }
        }
      }
      return List<MensajeModel>.from(data.map((m) => MensajeModel.fromJson(m)));
    } else {
      throw Exception(data["error"] ?? "Error al obtener mensajes");
    }
  }

  static Future<ConversacionModel> obtenerOCrearConversacion({
    required String uid1,
    required String uid2,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/conversacion"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"uid1": uid1, "uid2": uid2}),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return ConversacionModel.fromJson(data);
    } else {
      throw Exception(data["error"] ?? "Error al crear conversación");
    }
  }

  static Future<List<ConversacionModel>> obtenerConversaciones(
    String uid,
  ) async {
    final response = await http.get(Uri.parse("$baseUrl/conversaciones/$uid"));

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return List<ConversacionModel>.from(
        data.map((c) => ConversacionModel.fromJson(c)),
      );
    } else {
      throw Exception(data["error"] ?? "Error al obtener conversaciones");
    }
  }

  static Future<void> marcarComoLeidos({
    required String conversacionId,
    required String userId,
  }) async {
    try {
      await http.patch(
        Uri.parse("$baseUrl/mensajes/$conversacionId/leer"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"userId": userId}),
      );
    } catch (_) {
      // Falla silenciosa
    }
  }

  static Future<MensajeModel> enviarMensajeAudio({
    required String conversacionId,
    required String remitenteId,
    required File archivoAudio,
  }) async {
    final request = http.MultipartRequest(
      "POST",
      Uri.parse("$baseUrl/mensaje-audio"),
    );

    request.fields["conversacionId"] = conversacionId;
    request.fields["remitenteId"] = remitenteId;
    request.files.add(
      await http.MultipartFile.fromPath("audio", archivoAudio.path),
    );

    final response = await request.send();
    final responseBody = await response.stream.bytesToString();
    var data = jsonDecode(responseBody);

    if (response.statusCode == 201) {
      // CORREGIR URL del audio
      if (data['audioUrl'] != null) {
        String audioUrl = data['audioUrl'];
        if (audioUrl.startsWith('/')) {
          data['audioUrl'] = "$audioBaseUrl$audioUrl";
        }
      }
      return MensajeModel.fromJson(data);
    } else {
      throw Exception(data["error"] ?? "Error al enviar audio");
    }
  }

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
      request.fields["nombre"] = nombre;
      request.fields["creadorId"] = creadorId;
      request.fields["participantes"] = jsonEncode(participantes);
      request.files.add(
        http.MultipartFile.fromBytes(
          "foto",
          fotoBytes,
          filename: nombreArchivoFoto,
        ),
      );

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();
      final data = jsonDecode(responseBody);

      if (response.statusCode == 201) {
        return ConversacionModel.fromJson(data);
      }
      throw Exception(data["error"] ?? "Error al crear el grupo");
    }

    // Sin foto: JSON como antes
    final response = await http.post(
      Uri.parse("$baseUrl/grupo"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "nombre": nombre,
        "creadorId": creadorId,
        "participantes": participantes,
      }),
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 201) {
      return ConversacionModel.fromJson(data);
    }
    throw Exception(data["error"] ?? "Error al crear el grupo");
  }

  static Future<void> eliminarConversacionSiEstaVacia(
    String conversacionId,
  ) async {
    try {
      await http.delete(
        Uri.parse("$baseUrl/conversacion/$conversacionId/vacia"),
      );
    } catch (_) {
      // Falla silenciosa
    }
  }

  // ─── OBTENER PARTICIPANTES DE UN GRUPO ─────────────────
  static Future<List<Map<String, dynamic>>> obtenerParticipantes(
    String conversacionId,
  ) async {
    final response = await http.get(
      Uri.parse("$baseUrl/participantes/$conversacionId"),
      headers: {"Content-Type": "application/json"},
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return List<Map<String, dynamic>>.from(data);
    } else {
      throw Exception(data["error"] ?? "Error al obtener participantes");
    }
  }

  static Future<void> vaciarConversacion(
    String conversacionId, {
    String? userId,
  }) async {
    final uri = userId != null && userId.isNotEmpty
        ? Uri.parse(
            "$baseUrl/conversacion/$conversacionId/mensajes?userId=$userId",
          )
        : Uri.parse("$baseUrl/conversacion/$conversacionId/mensajes");

    final response = await http.delete(
      uri,
      headers: {"Content-Type": "application/json"},
      body: userId != null ? jsonEncode({"userId": userId}) : null,
    );

    if (response.statusCode != 200) {
      throw Exception("Error al vaciar conversación");
    }
  }

  static Future<void> eliminarMensaje(
    String mensajeId,
    String userId,
    bool paraTodos,
  ) async {
    final response = await http.delete(
      Uri.parse("$baseUrl/mensaje/$mensajeId"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"userId": userId, "paraTodos": paraTodos}),
    );
    if (response.statusCode != 200) {
      throw Exception("Error al eliminar mensaje");
    }
  }

  // Envío de audio por bytes (para Web)
  static Future<MensajeModel> enviarMensajeAudioBytes({
    required String conversacionId,
    required String remitenteId,
    required Uint8List audioBytes,
    required String nombreArchivo,
  }) async {
    final request = http.MultipartRequest(
      "POST",
      Uri.parse("$baseUrl/mensaje-audio"),
    );

    request.fields["conversacionId"] = conversacionId;
    request.fields["remitenteId"] = remitenteId;
    request.files.add(
      http.MultipartFile.fromBytes(
        "audio",
        audioBytes,
        filename: nombreArchivo,
      ),
    );

    final response = await request.send();
    final responseBody = await response.stream.bytesToString();
    var data = jsonDecode(responseBody);

    if (response.statusCode == 201) {
      if (data['audioUrl'] != null) {
        String audioUrl = data['audioUrl'];
        if (audioUrl.startsWith('/')) {
          data['audioUrl'] = "$audioBaseUrl$audioUrl";
        }
      }
      return MensajeModel.fromJson(data);
    } else {
      throw Exception(data["error"] ?? "Error al enviar audio");
    }
  }

  static Future<MensajeModel> transcribirMensajeAudio({
    required String mensajeId,
    required String userId,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/mensaje/$mensajeId/transcribir"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"userId": userId}),
    );

    var data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      if (data['audioUrl'] != null) {
        String audioUrl = data['audioUrl'];
        if (audioUrl.startsWith('/')) {
          data['audioUrl'] = "$audioBaseUrl$audioUrl";
        }
      }
      return MensajeModel.fromJson(data);
    } else {
      throw Exception(data["error"] ?? "Error al transcribir audio");
    }
  }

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

    final response = await request.send();
    final responseBody = await response.stream.bytesToString();
    final data = jsonDecode(responseBody);

    if (response.statusCode == 200) {
      return ConversacionModel.fromJson(data);
    } else {
      throw Exception(data["error"] ?? "Error al editar el grupo");
    }
  }

  static Future<void> agregarParticipanteGrupo({
    required String conversacionId,
    required String uid,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/grupo/$conversacionId/participante"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"uid": uid}),
    );

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data["error"] ?? "Error al agregar participante");
    }
  }

  static Future<void> eliminarParticipanteGrupo({
    required String conversacionId,
    required String uid,
  }) async {
    final response = await http.delete(
      Uri.parse("$baseUrl/grupo/$conversacionId/participante/$uid"),
    );

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data["error"] ?? "Error al eliminar participante");
    }
  }
}
