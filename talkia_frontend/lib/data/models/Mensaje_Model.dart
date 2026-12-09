
class MensajeModel {
  final String? id;
  final String conversacionId;
  final String remitenteId;
  final String tipo;

  final String? textoOriginal;
  final String? idiomaOriginal;
  final Map<String, String> textoTraducido;

  final String? audioUrl;
  final DateTime fecha;

  final bool leido;
  final String? remitenteNombre;

  // NUEVOS CAMPOS
  final List<String> leidoPor;
  final List<String> ocultos;

  MensajeModel({
    this.id,
    required this.conversacionId,
    required this.remitenteId,
    this.tipo = "texto",
    this.textoOriginal,
    this.idiomaOriginal,
    this.textoTraducido = const {},
    this.audioUrl,
    required this.fecha,
    this.leido = false,
    this.remitenteNombre,
    this.leidoPor = const [],
    this.ocultos = const [],
  });

  // ==========================================
  // CONVERTIR JSON A MODELO
  // ==========================================

  factory MensajeModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return MensajeModel(
      id: json['id']?.toString(),

      conversacionId:
          json['conversacionId'] as String,

      remitenteId:
          json['remitenteId'] as String,

      tipo: json['tipo'] ?? 'texto',

      textoOriginal:
          json['textoOriginal']?.toString(),

      idiomaOriginal:
          json['idiomaOriginal']?.toString(),

      textoTraducido:
          json['textoTraducido'] is Map
              ? Map<String, String>.from(
                  json['textoTraducido'],
                )
              : <String, String>{},

      audioUrl:
          json['audioUrl']?.toString(),

      fecha: _convertirFecha(json['fecha']),

      leido: json['leido'] == true,

      remitenteNombre:
          json['remitenteNombre']?.toString(),

      leidoPor: _convertirLista(
        json['leidoPor'],
      ),

      ocultos: _convertirLista(
        json['ocultos'],
      ),
    );
  }

  // ==========================================
  // CONVERTIR FECHA A HORA LOCAL
  // ==========================================

  static DateTime _convertirFecha(dynamic valor) {
    if (valor is DateTime) {
      return valor.toLocal();
    }

    if (valor is String) {
      final fecha = DateTime.tryParse(valor);

      if (fecha != null) {
        return fecha.toLocal();
      }
    }

    // Compatibilidad con timestamps de Firestore.
    if (valor is Map) {
      final segundos =
          valor['_seconds'] ?? valor['seconds'];

      final nanosegundos =
          valor['_nanoseconds'] ??
          valor['nanoseconds'] ??
          0;

      if (segundos is num &&
          nanosegundos is num) {
        return DateTime.fromMillisecondsSinceEpoch(
          segundos.toInt() * 1000 +
              nanosegundos.toInt() ~/ 1000000,
          isUtc: true,
        ).toLocal();
      }
    }

    throw const FormatException(
      'Fecha del mensaje inválida.',
    );
  }

  // ==========================================
  // CONVERTIR LISTAS DE FIREBASE
  // ==========================================

  static List<String> _convertirLista(
    dynamic valor,
  ) {
    if (valor is! List) {
      return [];
    }

    return valor.whereType<String>().toList();
  }

  // ==========================================
  // IDENTIFICAR TIPO DE MENSAJE
  // ==========================================

  bool get esAudio => tipo == 'audio';

  bool get esTexto => tipo == 'texto';

  // ==========================================
  // VERIFICAR SI ES UN MENSAJE PROPIO
  // ==========================================

  bool esPropio(String usuarioId) {
    return remitenteId == usuarioId;
  }

  // ==========================================
  // VERIFICAR LECTURA POR USUARIO
  // ==========================================

  bool fueLeidoPor(
    String usuarioId, {
    bool esGrupo = false,
  }) {
    if (usuarioId == remitenteId) {
      return true;
    }

    if (leidoPor.contains(usuarioId)) {
      return true;
    }

    // Compatibilidad con mensajes individuales
    // anteriores a esta actualización.
    return !esGrupo && leido;
  }

  // ==========================================
  // VERIFICAR MENSAJE OCULTO
  // ==========================================

  bool estaOcultoPara(String usuarioId) {
    return ocultos.contains(usuarioId);
  }

  // ==========================================
  // OBTENER TEXTO TRADUCIDO
  // ==========================================

  String obtenerTraduccion(String idioma) {
    return textoTraducido[idioma] ??
        textoOriginal ??
        '';
  }

  // ==========================================
  // VERIFICAR SI SE PUEDE EDITAR
  // ==========================================

  bool puedeEditar(String usuarioId) {
    if (!esPropio(usuarioId) || !esTexto) {
      return false;
    }

    final diferencia =
        DateTime.now().difference(fecha);

    return !diferencia.isNegative &&
        diferencia.inSeconds < 300;
  }

  // ==========================================
  // VERIFICAR ELIMINACIÓN PARA TODOS
  // ==========================================

  bool puedeEliminarParaTodos(String usuarioId) {
    if (!esPropio(usuarioId)) {
      return false;
    }

    final diferencia =
        DateTime.now().difference(fecha);

    return !diferencia.isNegative &&
        diferencia.inSeconds < 300;
  }

  // ==========================================
  // CONVERTIR MODELO A JSON
  // ==========================================

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'conversacionId': conversacionId,
      'remitenteId': remitenteId,
      'tipo': tipo,
      'textoOriginal': textoOriginal,
      'idiomaOriginal': idiomaOriginal,
      'textoTraducido': textoTraducido,
      'audioUrl': audioUrl,
      'fecha': fecha.toUtc().toIso8601String(),
      'leido': leido,
      'remitenteNombre': remitenteNombre,
      'leidoPor': leidoPor,
      'ocultos': ocultos,
    };
  }
}
