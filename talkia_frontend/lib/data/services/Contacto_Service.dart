
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../models/Contacto_Model.dart';
import 'Usuario_Service.dart';

class ContactoService {

  // ==========================================
  // CONFIGURACIÓN DEL SERVIDOR
  // ==========================================

  static String get baseUrl {
    if (kIsWeb) {
      return "http://localhost:3000/api/contactos";
    }

    if (Platform.isAndroid) {
      return "http://127.0.0.1:3000/api/contactos";
    }

    return "http://localhost:3000/api/contactos";
  }

  // ==========================================
  // AUTENTICACIÓN JWT
  // ==========================================

  static Future<Map<String, String>> _headersAuth() async {
    final token = await UsuarioService.obtenerToken();

    if (token == null || token.isEmpty) {
      throw Exception(
        "No hay una sesión activa. Inicia sesión nuevamente.",
      );
    }

    return {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
      "Accept": "application/json",
    };
  }

  // ==========================================
  // PROCESAR RESPUESTAS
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

    throw Exception(
      data is Map
          ? data["error"] ?? mensajeError
          : "$mensajeError (${response.statusCode})",
    );
  }

  // ==========================================
  // AGREGAR CONTACTO
  // ==========================================

  static Future<ContactoModel> agregarContacto({
    required String duenoId,
    required String contactoId,
    required String nombrePersonalizado,
  }) async {
    final response = await http.post(
      Uri.parse(baseUrl),
      headers: await _headersAuth(),
      body: jsonEncode({
        "duenoId": duenoId,
        "contactoId": contactoId,
        "nombrePersonalizado":
            nombrePersonalizado.trim(),
      }),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 201,
      mensajeError: "Error al agregar contacto",
    );

    return ContactoModel.fromJson(
      Map<String, dynamic>.from(data),
    );
  }

  // ==========================================
  // LISTAR CONTACTOS
  // ==========================================

  static Future<List<ContactoModel>> listarContactos(
    String duenoId,
  ) async {
    final response = await http.get(
      Uri.parse("$baseUrl/$duenoId"),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al listar contactos",
    );

    return (data as List).map((c) {
      return ContactoModel.fromJson(
        Map<String, dynamic>.from(c),
      );
    }).toList();
  }

  // ==========================================
  // LISTAR CONTACTOS FAVORITOS
  // ==========================================

  static Future<List<ContactoModel>> listarFavoritos(
    String duenoId,
  ) async {
    final response = await http.get(
      Uri.parse("$baseUrl/favoritos/$duenoId"),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al listar favoritos",
    );

    return (data as List).map((c) {
      return ContactoModel.fromJson(
        Map<String, dynamic>.from(c),
      );
    }).toList();
  }

  // ==========================================
  // BUSCAR USUARIOS PARA AGREGAR
  // ==========================================

  static Future<List<UsuarioContacto>> buscarUsuario({
    required String duenoId,
    required String query,
  }) async {
    if (query.trim().isEmpty) return [];

    final uri = Uri.parse(
      "$baseUrl/buscar-usuario/$duenoId",
    ).replace(
      queryParameters: {
        "q": query.trim(),
      },
    );

    final response = await http.get(
      uri,
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al buscar usuario",
    );

    return (data as List).map((u) {
      return UsuarioContacto.fromJson(
        Map<String, dynamic>.from(u),
      );
    }).toList();
  }

  // ==========================================
  // BUSCAR EN MIS CONTACTOS
  // ==========================================

  static Future<List<ContactoModel>>
      buscarEnMisContactos({
    required String duenoId,
    required String query,
  }) async {
    final uri = Uri.parse(
      "$baseUrl/mis-contactos/$duenoId",
    ).replace(
      queryParameters: {
        "q": query.trim(),
      },
    );

    final response = await http.get(
      uri,
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al buscar en contactos",
    );

    return (data as List).map((c) {
      return ContactoModel.fromJson(
        Map<String, dynamic>.from(c),
      );
    }).toList();
  }

  // ==========================================
  // ACTUALIZAR NOMBRE PERSONALIZADO
  // ==========================================

  static Future<void> actualizarNombre({
    required String contactoId,
    required String nuevoNombre,
  }) async {
    if (nuevoNombre.trim().isEmpty) {
      throw Exception(
        "El nombre no puede estar vacío.",
      );
    }

    final response = await http.patch(
      Uri.parse("$baseUrl/$contactoId"),
      headers: await _headersAuth(),
      body: jsonEncode({
        "nombrePersonalizado":
            nuevoNombre.trim(),
      }),
    ).timeout(const Duration(seconds: 30));

    _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al actualizar contacto",
    );
  }

  // ==========================================
  // AGREGAR O QUITAR FAVORITO
  // DESDE MIS CONTACTOS
  // ==========================================

  static Future<void> actualizarFavorito({
    required String contactoId,
    required bool favorito,
  }) async {
    final response = await http.patch(
      Uri.parse(
        "$baseUrl/$contactoId/favorito",
      ),
      headers: await _headersAuth(),
      body: jsonEncode({
        "favorito": favorito,
      }),
    ).timeout(const Duration(seconds: 30));

    _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al actualizar favorito",
    );
  }

  // ==========================================
  // AGREGAR O QUITAR FAVORITO
  // DESDE LA LISTA DE CONVERSACIONES
  // ==========================================

  static Future<void> actualizarFavoritoPorUsuario({
    required String contactoId,
    required bool favorito,
  }) async {
    final response = await http.patch(
      Uri.parse(
        "$baseUrl/favorito-usuario/$contactoId",
      ),
      headers: await _headersAuth(),
      body: jsonEncode({
        "favorito": favorito,
      }),
    ).timeout(const Duration(seconds: 30));

    _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al actualizar favorito",
    );
  }

  // ==========================================
  // ELIMINAR CONTACTO
  // ==========================================

  static Future<void> eliminarContacto(
    String contactoId,
  ) async {
    final response = await http.delete(
      Uri.parse("$baseUrl/$contactoId"),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al eliminar contacto",
    );
  }

  // ==========================================
  // PERSONAS DISPONIBLES PARA GRUPOS
  // ==========================================

  static Future<List<UsuarioContacto>>
      personasDisponibles(
    String duenoId,
  ) async {
    final response = await http.get(
      Uri.parse(
        "$baseUrl/personas-disponibles/$duenoId",
      ),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al obtener personas",
    );

    return (data as List).map((u) {
      return UsuarioContacto.fromJson(
        Map<String, dynamic>.from(u),
      );
    }).toList();
  }

  // ==========================================
  // OBTENER INFORMACIÓN COMPLETA DEL CONTACTO
  // ==========================================

  static Future<Map<String, dynamic>>
      obtenerInformacionContacto({
    required String duenoId,
    required String contactoId,
  }) async {
    final response = await http.get(
      Uri.parse(
        "$baseUrl/nombre-amostrar/$duenoId/$contactoId",
      ),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al obtener contacto",
    );

    return Map<String, dynamic>.from(data);
  }

  // ==========================================
  // OBTENER NOMBRE Y FOTO
  // COMPATIBILIDAD CON CHATVIEW
  // ==========================================

  static Future<Map<String, String>>
      obtenerDatosAMostrar({
    required String duenoId,
    required String contactoId,
  }) async {
    final data = await obtenerInformacionContacto(
      duenoId: duenoId,
      contactoId: contactoId,
    );

    return {
      'nombre':
          data['nombreAMostrar']?.toString() ?? '',

      'foto':
          data['foto_url']?.toString() ?? '',
    };
  }

  // ==========================================
  // OBTENER SOLAMENTE EL NOMBRE
  // ==========================================

  static Future<String> obtenerNombreAMostrar({
    required String duenoId,
    required String contactoId,
  }) async {
    final datos = await obtenerDatosAMostrar(
      duenoId: duenoId,
      contactoId: contactoId,
    );

    return datos['nombre'] ?? '';
  }

  // ==========================================
  // GRUPOS EN COMÚN
  // ==========================================

  static Future<List<Map<String, dynamic>>>
      gruposEnComun({
    required String duenoId,
    required String contactoId,
  }) async {
    final response = await http.get(
      Uri.parse(
        "$baseUrl/grupos-en-comun/$duenoId/$contactoId",
      ),
      headers: await _headersAuth(),
    ).timeout(const Duration(seconds: 30));

    final data = _procesarRespuesta(
      response,
      codigoEsperado: 200,
      mensajeError: "Error al obtener grupos en común",
    );

    return List<Map<String, dynamic>>.from(data);
  }
}
