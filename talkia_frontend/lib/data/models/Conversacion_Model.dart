class ConversacionModel {
  final String id;
  final List<String> participantes;
  final String tipo;
  final DateTime fechaCreacion;
  final DateTime fechaActualizacion;

  final String? ultimoMensaje;
  final Map<String, String>? ultimoMensajeTraducido;
  final Map<String, dynamic>? contacto;

  final String? nombre;
  final bool esGrupo;
  final int? cantidadMiembros;
  final String? nombreMostrar;
  final bool esContacto;

  // Foto del grupo (viene de foto_url en la conversación)
  final String? fotoGrupo;

  // NUEVOS CAMPOS
  final int cantidadNoLeidos;
  final Map<String, int> noLeidos;
  final bool esFavorito;
  final String? ultimoRemitenteId;

  ConversacionModel({
    required this.id,
    required this.participantes,
    required this.tipo,
    required this.fechaCreacion,
    required this.fechaActualizacion,
    this.ultimoMensaje,
    this.ultimoMensajeTraducido,
    this.contacto,
    this.nombre,
    this.esGrupo = false,
    this.cantidadMiembros,
    this.nombreMostrar,
    this.esContacto = false,
    this.fotoGrupo,
    this.cantidadNoLeidos = 0,
    this.noLeidos = const {},
    this.esFavorito = false,
    this.ultimoRemitenteId,
  });

  // CONVERTIR JSON A MODELO

  factory ConversacionModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return ConversacionModel(
      id: json['id'] as String,

      participantes: List<String>.from(
        json['participantes'] ?? [],
      ),

      tipo: json['tipo'] ?? 'individual',

      fechaCreacion: _convertirFecha(
        json['fechaCreacion'],
      ),

      fechaActualizacion: _convertirFecha(
        json['fechaActualizacion'],
      ),

      ultimoMensaje:
          json['ultimoMensaje']?.toString(),

      ultimoMensajeTraducido:
          json['ultimoMensajeTraducido'] is Map
              ? Map<String, String>.from(
                  json['ultimoMensajeTraducido'],
                )
              : null,

      contacto: json['contacto'] is Map
          ? Map<String, dynamic>.from(
              json['contacto'],
            )
          : null,

      nombre: json['nombre']?.toString(),

      esGrupo:
          json['tipo'] == 'grupal' ||
          json['esGrupo'] == true,

      cantidadMiembros:
          json['cantidadMiembros'] != null
              ? _convertirEntero(
                  json['cantidadMiembros'],
                )
              : null,

      nombreMostrar:
          json['nombreMostrar']?.toString(),

      esContacto: json['esContacto'] == true,

      fotoGrupo: json['foto_url']?.toString(),

      cantidadNoLeidos: _convertirEntero(
        json['cantidadNoLeidos'],
      ),

      noLeidos: _convertirContadores(
        json['noLeidos'],
      ),

      esFavorito:
          (json['esFavorito'] ??
              json['favorito']) == true,

      ultimoRemitenteId:
          json['ultimoRemitenteId']?.toString(),
    );
  }

  // CONVERTIR FECHAS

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
      'Fecha de conversación inválida.',
    );
  }

  // CONVERTIR CONTADORES

  static int _convertirEntero(dynamic valor) {
    final numero = valor is num
        ? valor.toInt()
        : int.tryParse(
              valor?.toString() ?? '0',
            ) ??
            0;

    return numero < 0 ? 0 : numero;
  }

  static Map<String, int> _convertirContadores(
    dynamic valor,
  ) {
    if (valor is! Map) {
      return {};
    }

    return valor.map<String, int>(
      (key, value) => MapEntry(
        key.toString(),
        _convertirEntero(value),
      ),
    );
  }

  // MENSAJES NO LEÍDOS

  bool get tieneNoLeidos =>
      cantidadNoLeidos > 0;

  String get contadorVisible {
    return cantidadNoLeidos > 99
        ? '99+'
        : cantidadNoLeidos.toString();
  }

  int obtenerNoLeidosDeUsuario(
    String usuarioId,
  ) {
    return noLeidos[usuarioId] ?? 0;
  }

  // ESTADO EN LÍNEA

  bool get enLinea {
    if (esGrupo || contacto == null) {
      return false;
    }

    if (contacto?['enLinea'] != true) {
      return false;
    }

    final fecha = ultimaConexion;

    if (fecha == null) {
      return false;
    }

    final diferencia =
        DateTime.now().difference(fecha);

    return !diferencia.isNegative &&
        diferencia.inSeconds < 90;
  }

  // ÚLTIMA CONEXIÓN

  DateTime? get ultimaConexion {
    final valor = contacto?['ultimaConexion'];

    if (valor == null) return null;

    try {
      return _convertirFecha(valor);
    } catch (_) {
      return null;
    }
  }

  String get textoPresencia {
    if (esGrupo) {
      return '${cantidadMiembros ?? participantes.length} miembros';
    }

    if (enLinea) {
      return 'En línea';
    }

    final fecha = ultimaConexion;

    if (fecha == null) {
      return 'Sin actividad reciente';
    }

    final ahora = DateTime.now();
    final diferencia = ahora.difference(fecha);

    if (diferencia.isNegative) {
      return 'Sin actividad reciente';
    }

    if (diferencia.inMinutes < 1) {
      return 'Activo hace un momento';
    }

    if (diferencia.inMinutes < 60) {
      final minutos = diferencia.inMinutes;

      return minutos == 1
          ? 'Activo hace 1 minuto'
          : 'Activo hace $minutos minutos';
    }

    if (diferencia.inHours < 24) {
      final horas = diferencia.inHours;

      return horas == 1
          ? 'Activo hace 1 hora'
          : 'Activo hace $horas horas';
    }

    final ayer = DateTime(
      ahora.year,
      ahora.month,
      ahora.day - 1,
    );

    final diaConexion = DateTime(
      fecha.year,
      fecha.month,
      fecha.day,
    );

    if (diaConexion == ayer) {
      return 'Últ. vez ayer a las ${_formatoHora(fecha)}';
    }

    return 'Últ. vez ${fecha.day}/${fecha.month}/${fecha.year}';
  }

  // DATOS DEL CONTACTO

  String? get contactoId =>
      contacto?['id']?.toString();

  // Foto: del grupo si es grupo, del contacto si no
  String get fotoUrl {
    if (esGrupo) return fotoGrupo ?? '';
    return contacto?['foto_url']?.toString() ?? '';
  }

  String get idiomaContacto =>
      contacto?['idioma']?.toString() ??
      contacto?['idiomaPredeterminado']?.toString() ??
      'Español';

  String get nombreConversacion {
    if (esGrupo) {
      return nombre ?? 'Grupo';
    }

    if (nombreMostrar != null &&
        nombreMostrar!.trim().isNotEmpty) {
      return nombreMostrar!;
    }

    final nombreContacto =
        contacto?['nombre'] ?? '';

    final apellidoContacto =
        contacto?['apellido'] ?? '';

    final completo =
        '$nombreContacto $apellidoContacto'.trim();

    return completo.isEmpty
        ? 'Usuario'
        : completo;
  }

  // ÚLTIMO MENSAJE

  bool get tieneMensajes =>
      ultimoMensaje != null &&
      ultimoMensaje!.trim().isNotEmpty;

  bool ultimoMensajeEsPropio(
    String usuarioId,
  ) {
    return ultimoRemitenteId == usuarioId;
  }

  String obtenerUltimoMensaje(
    String idiomaUsuario,
  ) {
    return ultimoMensajeTraducido?[idiomaUsuario] ??
        ultimoMensaje ??
        '';
  }

  // FORMATO DE HORA

  static String _formatoHora(DateTime fecha) {
    final local = fecha.toLocal();

    final hora = local.hour % 12 == 0
        ? 12
        : local.hour % 12;

    final minuto = local.minute
        .toString()
        .padLeft(2, '0');

    final periodo = local.hour >= 12
        ? 'p. m.'
        : 'a. m.';

    return '$hora:$minuto $periodo';
  }

  String get horaUltimoMensaje {
    final fecha = fechaActualizacion.toLocal();
    final ahora = DateTime.now();

    final hoy = DateTime(
      ahora.year,
      ahora.month,
      ahora.day,
    );

    final diaMensaje = DateTime(
      fecha.year,
      fecha.month,
      fecha.day,
    );

    final ayer = DateTime(
      ahora.year,
      ahora.month,
      ahora.day - 1,
    );

    if (diaMensaje == hoy) {
      return _formatoHora(fecha);
    }

    if (diaMensaje == ayer) {
      return 'Ayer';
    }

    final dias = DateTime.utc(
      hoy.year,
      hoy.month,
      hoy.day,
    ).difference(
      DateTime.utc(
        fecha.year,
        fecha.month,
        fecha.day,
      ),
    ).inDays;

    if (dias >= 2 && dias < 7) {
      const nombresDias = [
        'Lunes',
        'Martes',
        'Miércoles',
        'Jueves',
        'Viernes',
        'Sábado',
        'Domingo',
      ];

      return nombresDias[fecha.weekday - 1];
    }

    final dia =
        fecha.day.toString().padLeft(2, '0');

    final mes =
        fecha.month.toString().padLeft(2, '0');

    return '$dia/$mes/${fecha.year}';
  }

  // ACTUALIZAR MODELO LOCAL

  ConversacionModel copyWith({
    int? cantidadNoLeidos,
    Map<String, int>? noLeidos,
    bool? esFavorito,
    Map<String, dynamic>? contacto,
  }) {
    return ConversacionModel(
      id: id,
      participantes: participantes,
      tipo: tipo,
      fechaCreacion: fechaCreacion,
      fechaActualizacion: fechaActualizacion,
      ultimoMensaje: ultimoMensaje,
      ultimoMensajeTraducido: ultimoMensajeTraducido,
      contacto: contacto ?? this.contacto,
      nombre: nombre,
      esGrupo: esGrupo,
      cantidadMiembros: cantidadMiembros,
      nombreMostrar: nombreMostrar,
      esContacto: esContacto,
      fotoGrupo: fotoGrupo,
      cantidadNoLeidos:
          cantidadNoLeidos ?? this.cantidadNoLeidos,
      noLeidos: noLeidos ?? this.noLeidos,
      esFavorito: esFavorito ?? this.esFavorito,
      ultimoRemitenteId: ultimoRemitenteId,
    );
  }

  // CONVERTIR MODELO A JSON

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'participantes': participantes,
      'tipo': tipo,

      'fechaCreacion':
          fechaCreacion.toUtc().toIso8601String(),

      'fechaActualizacion':
          fechaActualizacion.toUtc().toIso8601String(),

      'ultimoMensaje': ultimoMensaje,
      'ultimoMensajeTraducido': ultimoMensajeTraducido,
      'contacto': contacto,
      'nombre': nombre,
      'esGrupo': esGrupo,
      'cantidadMiembros': cantidadMiembros,
      'nombreMostrar': nombreMostrar,
      'esContacto': esContacto,
      'foto_url': fotoGrupo,
      'cantidadNoLeidos': cantidadNoLeidos,
      'noLeidos': noLeidos,
      'esFavorito': esFavorito,
      'ultimoRemitenteId': ultimoRemitenteId,
    };
  }
}