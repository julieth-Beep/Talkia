import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Una videollamada hecha o recibida.
class RegistroLlamada {
  final String conversacionId;
  final String nombre;
  final bool esGrupo;
  final bool entrante;
  final int fechaMs;
  final int duracionSeg;

  const RegistroLlamada({
    required this.conversacionId,
    required this.nombre,
    required this.esGrupo,
    required this.entrante,
    required this.fechaMs,
    required this.duracionSeg,
  });

  Map<String, dynamic> toJson() => {
        'conversacionId': conversacionId,
        'nombre': nombre,
        'esGrupo': esGrupo,
        'entrante': entrante,
        'fechaMs': fechaMs,
        'duracionSeg': duracionSeg,
      };

  factory RegistroLlamada.fromJson(Map<String, dynamic> j) => RegistroLlamada(
        conversacionId: (j['conversacionId'] ?? '').toString(),
        nombre: (j['nombre'] ?? 'Talkia').toString(),
        esGrupo: j['esGrupo'] == true,
        entrante: j['entrante'] == true,
        fechaMs: (j['fechaMs'] as num?)?.toInt() ?? 0,
        duracionSeg: (j['duracionSeg'] as num?)?.toInt() ?? 0,
      );
}

/// Una traducción hecha en la pantalla de Inicio.
class RegistroTraduccion {
  final String idiomaOrigen;
  final String idiomaDestino;
  final String textoOrigen;
  final String textoTraducido;
  final int fechaMs;

  const RegistroTraduccion({
    required this.idiomaOrigen,
    required this.idiomaDestino,
    required this.textoOrigen,
    required this.textoTraducido,
    required this.fechaMs,
  });

  Map<String, dynamic> toJson() => {
        'idiomaOrigen': idiomaOrigen,
        'idiomaDestino': idiomaDestino,
        'textoOrigen': textoOrigen,
        'textoTraducido': textoTraducido,
        'fechaMs': fechaMs,
      };

  factory RegistroTraduccion.fromJson(Map<String, dynamic> j) => RegistroTraduccion(
        idiomaOrigen: (j['idiomaOrigen'] ?? '').toString(),
        idiomaDestino: (j['idiomaDestino'] ?? '').toString(),
        textoOrigen: (j['textoOrigen'] ?? '').toString(),
        textoTraducido: (j['textoTraducido'] ?? '').toString(),
        fechaMs: (j['fechaMs'] as num?)?.toInt() ?? 0,
      );
}

/// Historial guardado en el dispositivo (por usuario): videollamadas y
/// traducciones. No usa el backend, así que funciona sin conexión.
class HistorialService {
  HistorialService._();

  static const int _maxLlamadas = 100;
  static const int _maxTraducciones = 50;

  static String _kLlamadas(String uid) => 'historial_llamadas_$uid';
  static String _kTraducciones(String uid) => 'historial_traducciones_$uid';

  static Future<List<Map<String, dynamic>>> _leer(String clave) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final crudo = prefs.getString(clave);
      if (crudo == null || crudo.isEmpty) return [];
      final lista = jsonDecode(crudo);
      if (lista is! List) return [];
      return lista.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      debugPrint('Historial: no se pudo leer $clave: $e');
      return [];
    }
  }

  static Future<void> _escribir(String clave, List<Map<String, dynamic>> datos) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(clave, jsonEncode(datos));
    } catch (e) {
      debugPrint('Historial: no se pudo guardar $clave: $e');
    }
  }

  // ── Videollamadas ─────────────────────────────────────────────
  static Future<List<RegistroLlamada>> llamadas(String uid) async {
    final datos = await _leer(_kLlamadas(uid));
    return datos.map(RegistroLlamada.fromJson).toList();
  }

  static Future<void> registrarLlamada(String uid, RegistroLlamada r) async {
    final datos = await _leer(_kLlamadas(uid));
    datos.insert(0, r.toJson());
    if (datos.length > _maxLlamadas) datos.removeRange(_maxLlamadas, datos.length);
    await _escribir(_kLlamadas(uid), datos);
  }

  static Future<void> borrarLlamadas(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kLlamadas(uid));
    } catch (_) {}
  }

  // ── Traducciones ──────────────────────────────────────────────
  static Future<List<RegistroTraduccion>> traducciones(String uid) async {
    final datos = await _leer(_kTraducciones(uid));
    return datos.map(RegistroTraduccion.fromJson).toList();
  }

  static Future<void> registrarTraduccion(String uid, RegistroTraduccion r) async {
    final datos = await _leer(_kTraducciones(uid));
    // Evita duplicar la misma traducción dos veces seguidas.
    if (datos.isNotEmpty &&
        datos.first['textoOrigen'] == r.textoOrigen &&
        datos.first['idiomaDestino'] == r.idiomaDestino) {
      return;
    }
    datos.insert(0, r.toJson());
    if (datos.length > _maxTraducciones) datos.removeRange(_maxTraducciones, datos.length);
    await _escribir(_kTraducciones(uid), datos);
  }

  static Future<void> borrarTraducciones(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kTraducciones(uid));
    } catch (_) {}
  }
}
