
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import '../models/Usuario_Model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UsuarioService {
  static String get baseUrl {
    if (kIsWeb) {
      return "http://localhost:3000/api/usuarios";
    } else if (Platform.isAndroid) {
      return "http://127.0.0.1:3000/api/usuarios";
    } else if (Platform.isIOS) {
      return "http://localhost:3000/api/usuarios";
    } else {
      return "http://localhost:3000/api/usuarios";
    }
  }

  // OBTENER TOKEN
  static Future<String?> obtenerToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("token");
  }

  // HEADERS DE AUTENTICACIÓN
  static Future<Map<String, String>> _headersAuth() async {
    final token = await obtenerToken();

    if (token == null || token.isEmpty) {
      throw Exception("No hay una sesión activa.");
    }

    return {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
    };
  }

  // REGISTRAR USUARIO
  static Future<UsuarioModel> registrar({
    required String correo,
    required String password,
    required String nombre,
    required String apellido,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/registro"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "correo": correo,
        "password": password,
        "nombre": nombre,
        "apellido": apellido,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 201) {
      return UsuarioModel.fromJson(data);
    } else {
      throw Exception(
        data["error"] ?? "Error al registrar usuario",
      );
    }
  }

  // INICIAR SESIÓN
  static Future<Map<String, dynamic>> iniciarSesion({
    required String correo,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/login"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "correo": correo,
        "password": password,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString("token", data["token"]);

      return {
        "usuario": UsuarioModel.fromJson(data),
        "token": data["token"],
      };
    } else {
      throw Exception(
        data["error"] ?? "Credenciales incorrectas",
      );
    }
  }

  // COMPLETAR PERFIL
  static Future<UsuarioModel> completarPerfil({
    required String id,
    String? username,
    String? idiomaPredeterminado,
    String? fotoUrl,
  }) async {
    final body = <String, dynamic>{};

    if (username != null && username.trim().isNotEmpty) {
      body["username"] = username.trim();
    }

    if (idiomaPredeterminado != null &&
        idiomaPredeterminado.trim().isNotEmpty) {
      body["idiomaPredeterminado"] = idiomaPredeterminado;
    }

    if (fotoUrl != null && fotoUrl.trim().isNotEmpty) {
      body["foto_url"] = fotoUrl;
    }

    final response = await http.patch(
      Uri.parse("$baseUrl/$id/perfil"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(body),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return UsuarioModel.fromJson(data);
    } else {
      throw Exception(
        data["error"] ?? "Error al actualizar perfil",
      );
    }
  }

  // LOGIN CON GOOGLE
  static Future<Map<String, dynamic>> loginConGoogle({
    required String idToken,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/google"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"idToken": idToken}),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString("token", data["token"]);

      return {
        "usuario": UsuarioModel.fromJson(data),
        "token": data["token"],
      };
    } else {
      throw Exception(
        data["error"] ?? "Error al iniciar sesión con Google",
      );
    }
  }

  // RECUPERAR CONTRASEÑA
  static Future<String> solicitarRecuperacion({
    required String correo,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/recuperar"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"correo": correo}),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return data["mensaje"];
    } else {
      throw Exception(
        data["error"] ?? "Error al solicitar recuperación",
      );
    }
  }

  // RESTABLECER CONTRASEÑA
  static Future<String> restablecerContrasena({
    required String correo,
    required String token,
    required String nuevaPassword,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/restablecer"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "correo": correo,
        "token": token,
        "nuevaPassword": nuevaPassword,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return data["mensaje"];
    } else {
      throw Exception(
        data["error"] ?? "Error al restablecer contraseña",
      );
    }
  }

  // LISTAR USUARIOS
  static Future<List<UsuarioModel>> listarUsuarios({
    required String excluirId,
  }) async {
    final response = await http.get(
      Uri.parse(baseUrl).replace(
        queryParameters: {"excluir": excluirId},
      ),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return List<UsuarioModel>.from(
        data.map((u) => UsuarioModel.fromJson(u)),
      );
    } else {
      throw Exception(
        data["error"] ?? "Error al listar usuarios",
      );
    }
  }

  // ACTUALIZAR FOTO
  static Future<UsuarioModel> actualizarFotoPerfil({
    required String usuarioId,
    required File foto,
  }) async {
    final request = http.MultipartRequest(
      "PATCH",
      Uri.parse("$baseUrl/$usuarioId/foto"),
    );

    request.files.add(
      await http.MultipartFile.fromPath(
        "foto",
        foto.path,
      ),
    );

    final response = await request.send();
    final responseBody = await response.stream.bytesToString();
    final data = jsonDecode(responseBody);

    if (response.statusCode == 200) {
      return UsuarioModel.fromJson(data);
    } else {
      throw Exception(
        data["error"] ?? "Error al actualizar foto de perfil",
      );
    }
  }

  // ACTUALIZAR DATOS PERSONALES
  static Future<UsuarioModel> actualizarDatosPersonales({
    required String usuarioId,
    String? nombre,
    String? apellido,
    String? correo,
  }) async {
    final body = <String, dynamic>{};

    if (nombre != null) body["nombre"] = nombre;
    if (apellido != null) body["apellido"] = apellido;
    if (correo != null) body["correo"] = correo;

    final response = await http.patch(
      Uri.parse("$baseUrl/$usuarioId/datos"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(body),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return UsuarioModel.fromJson(data);
    } else {
      throw Exception(
        data["error"] ?? "Error al actualizar datos",
      );
    }
  }

  // ACTUALIZAR INFORMACIÓN
  static Future<UsuarioModel> actualizarInfo({
    required String usuarioId,
    required String info,
  }) async {
    final response = await http.patch(
      Uri.parse("$baseUrl/$usuarioId/info"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"info": info}),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return UsuarioModel.fromJson(data);
    } else {
      throw Exception(
        data["error"] ?? "Error al actualizar info",
      );
    }
  }

  // NOTIFICACIONES FIREBASE
  static Future<void> actualizarFcmToken({
    required String usuarioId,
    required String fcmToken,
  }) async {
    final token = await obtenerToken();

    if (token == null || token.isEmpty) return;

    final response = await http.patch(
      Uri.parse("$baseUrl/$usuarioId/fcm-token"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({"fcmToken": fcmToken}),
    );

    if (response.statusCode != 200) {
      throw Exception(
        "No se pudo registrar el dispositivo para notificaciones.",
      );
    }
  }

  // NOTIFICAR LLAMADA ENTRANTE
  static Future<void> notificarLlamada({
    required String conversacionId,
  }) async {
    final token = await obtenerToken();

    if (token == null || token.isEmpty) return;

    final endpoint = baseUrl.replaceFirst(
      "/api/usuarios",
      "/api/llamadas/notificar",
    );

    final response = await http.post(
      Uri.parse(endpoint),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({
        "conversacionId": conversacionId,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception("No se pudo notificar la llamada.");
    }
  }

  // ==========================================
  // NUEVO: SISTEMA DE PRESENCIA DE USUARIOS
  // ==========================================

  // ACTUALIZAR ESTADO EN LÍNEA
  static Future<void> actualizarPresencia({
    required String usuarioId,
    required bool enLinea,
  }) async {
    final response = await http.patch(
      Uri.parse("$baseUrl/$usuarioId/presencia"),
      headers: await _headersAuth(),
      body: jsonEncode({
        "enLinea": enLinea,
      }),
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception(
        "No se pudo actualizar el estado de conexión.",
      );
    }
  }

  // CONSULTAR ESTADO DE CONEXIÓN
  static Future<Map<String, dynamic>> obtenerPresencia({
    required String usuarioId,
  }) async {
    final response = await http.get(
      Uri.parse("$baseUrl/$usuarioId/presencia"),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception(
        "No se pudo consultar el estado de conexión.",
      );
    }

    final data = jsonDecode(response.body);

    return Map<String, dynamic>.from(data);
  }

  // FORMATEAR ÚLTIMA CONEXIÓN
  static String formatearPresencia({
    required bool enLinea,
    String? ultimaConexion,
  }) {
    if (enLinea) {
      return "En línea";
    }

    if (ultimaConexion == null ||
        ultimaConexion.isEmpty) {
      return "Sin actividad reciente";
    }

    final fecha = DateTime.tryParse(
      ultimaConexion,
    )?.toLocal();

    if (fecha == null) {
      return "Sin actividad reciente";
    }

    final ahora = DateTime.now();
    final diferencia = ahora.difference(fecha);

    if (diferencia.inMinutes < 1) {
      return "Activo hace un momento";
    }

    if (diferencia.inMinutes < 60) {
      final minutos = diferencia.inMinutes;

      return minutos == 1
          ? "Activo hace 1 minuto"
          : "Activo hace $minutos minutos";
    }

    if (diferencia.inHours < 24) {
      final horas = diferencia.inHours;

      return horas == 1
          ? "Activo hace 1 hora"
          : "Activo hace $horas horas";
    }

    final hoy = DateTime(
      ahora.year,
      ahora.month,
      ahora.day,
    );

    final diaConexion = DateTime(
      fecha.year,
      fecha.month,
      fecha.day,
    );

    final dias = hoy.difference(diaConexion).inDays;

    final hora = fecha.hour.toString().padLeft(2, '0');
    final minuto = fecha.minute.toString().padLeft(2, '0');

    if (dias == 1) {
      return "Últ. vez ayer a las $hora:$minuto";
    }

    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = fecha.month.toString().padLeft(2, '0');

    return "Últ. vez $dia/$mes/${fecha.year} a las $hora:$minuto";
  }
}
