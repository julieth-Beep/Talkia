
const path = require("path");
const db = require("../config/firebase");

const MensajeRepository = require("../repositories/MensajeRepository");
const ConversacionRepository = require("../repositories/ConversacionRepository");
const UsuarioRepository = require("../repositories/UsuarioRepository");

const TraduccionService = require("./TraduccionService");
const TranscripcionService = require("./TranscripcionService");
const DiccionarioService = require("./DiccionarioService");
const PushNotificationService = require("./PushNotificationService");

const Mensaje = require("../models/Mensaje");

class ChatService {

<<<<<<< HEAD
    const remitente = await UsuarioRepository.buscarPorId(remitenteId);
    const idiomaOriginal =
      remitente?.idiomaPredeterminado ||
      remitente?.idioma_predeterminado ||
      remitente?.idioma ||
      "Español";
=======
  // ==========================================
  // VALIDAR PARTICIPANTE
  // ==========================================
>>>>>>> ff94f20 (Mejoras de Talkia: notificaciones, estado en linea, favoritos y videollamadas)

  static async validarParticipante(conversacionId, userId) {
    const conversacion =
      await ConversacionRepository.obtenerPorId(conversacionId);

    if (!conversacion) {
      throw new Error("Conversación no encontrada.");
    }

    if (!(conversacion.participantes || []).includes(userId)) {
      throw new Error("Usuario no autorizado.");
    }

    return conversacion;
  }

  // ==========================================
  // ENVIAR NOTIFICACIONES
  // ==========================================

  static async notificarDestinatarios({
    conversacion,
    conversacionId,
    remitenteId,
    remitente,
  }) {
    const remitenteNombre = [
      remitente?.nombre,
      remitente?.apellido,
    ].filter(Boolean).join(" ") || "Talkia";

    const destinatarios = conversacion.participantes.filter(
      id => id !== remitenteId
    );

    await Promise.allSettled(
      destinatarios.map(async destinatarioId => {
        try {
          await PushNotificationService.enviarMensaje({
            destinatarioId,
            remitenteNombre,
            conversacionId,
          });
        } catch (error) {
          console.warn(
            "No se pudo enviar notificación:",
            error.message
          );
        }
      })
    );
  }

  // ==========================================
  // ENVIAR MENSAJE DE TEXTO
  // ==========================================

  static async enviarMensaje({
    conversacionId,
    remitenteId,
    texto,
  }) {
    if (typeof texto !== "string" || !texto.trim()) {
      throw new Error("El mensaje no puede estar vacío.");
    }

    texto = texto.trim();

    const conversacion = await this.validarParticipante(
      conversacionId,
      remitenteId
    );

    const remitente =
      await UsuarioRepository.buscarPorId(remitenteId);

    if (!remitente) {
      throw new Error("Remitente no encontrado.");
    }

    const idiomaOriginal =
      remitente.idiomaPredeterminado || "Español";

    const traducciones = await this.calcularTraducciones({
      texto,
      idiomaOriginal,
      participantes: conversacion.participantes,
      remitenteId,
    });

    const mensaje = new Mensaje({
      conversacionId,
      remitenteId,
      textoOriginal: texto,
      idiomaOriginal,
      textoTraducido: traducciones,
    });

    const mensajeGuardado =
      await MensajeRepository.guardar(mensaje);

    // Actualizar vista previa y contador de receptores.
    await ConversacionRepository.actualizarUltimoMensaje(
      conversacionId,
      texto,
      traducciones,
      remitenteId
    );

    // Enviar notificaciones sin bloquear el chat.
    this.notificarDestinatarios({
      conversacion,
      conversacionId,
      remitenteId,
      remitente,
    }).catch(console.error);

    return mensajeGuardado;
  }

<<<<<<< HEAD
  // ─── TRADUCCIONES PARA LOS DESTINATARIOS ────────────────
  // Agrupa los demás participantes por idioma (deduplicación):
  // si 3 miembros hablan Inglés, se hace UNA sola traducción, no tres.
  static async calcularTraducciones({ texto, idiomaOriginal, participantes, remitenteId }) {
    const otrosUids = participantes.filter(uid => uid !== remitenteId);
=======
  // ==========================================
  // CALCULAR TRADUCCIONES
  // ==========================================

  static async calcularTraducciones({
    texto,
    idiomaOriginal,
    participantes,
    remitenteId,
  }) {
    const otrosUids = participantes.filter(
      uid => uid !== remitenteId
    );
>>>>>>> ff94f20 (Mejoras de Talkia: notificaciones, estado en linea, favoritos y videollamadas)

    const otros = await Promise.all(
      otrosUids.map(uid =>
        UsuarioRepository.buscarPorId(uid)
      )
    );

    // Por cada idioma único, guardamos un uid "representante"
    // (el representante se usa para buscar el diccionario personalizado)
    const representantePorIdioma = {};

    otros.forEach(usuario => {
      if (!usuario) return;
<<<<<<< HEAD
      const idioma =
        usuario.idiomaPredeterminado ||
        usuario.idioma_predeterminado ||
        usuario.idioma ||
        "Español";
=======

      const idioma =
        usuario.idiomaPredeterminado || "Español";

>>>>>>> ff94f20 (Mejoras de Talkia: notificaciones, estado en linea, favoritos y videollamadas)
      if (!representantePorIdioma[idioma]) {
        representantePorIdioma[idioma] = usuario.id;
      }
    });

    const traducciones = {};

    for (const [idioma, uidRepresentante] of
      Object.entries(representantePorIdioma)) {

      if (idioma === idiomaOriginal) continue;

      const textoConDiccionario =
        await DiccionarioService.aplicarDiccionario(
          texto,
          remitenteId,
          uidRepresentante
        );

      traducciones[idioma] =
        await TraduccionService.traducir(
          textoConDiccionario,
          idioma,
          idiomaOriginal
        );
    }

    return traducciones;
  }

  // ==========================================
  // OBTENER MENSAJES
  // ==========================================

  static async obtenerMensajes(
    conversacionId,
    limit = 50,
    userId = null,
    antes = null
  ) {
    if (userId) {
      await this.validarParticipante(
        conversacionId,
        userId
      );
    }

    const mensajes =
      await MensajeRepository.obtenerPorConversacion(
        conversacionId,
        limit,
        antes,
        userId
      );

    mensajes.sort((a, b) =>
      new Date(a.fecha).getTime() -
      new Date(b.fecha).getTime()
    );

    const uids = [
      ...new Set(mensajes.map(m => m.remitenteId))
    ];

    const usuarios = await Promise.all(
      uids.map(uid =>
        UsuarioRepository.buscarPorId(uid)
      )
    );

    const nombrePorUid = {};

    usuarios.forEach(usuario => {
      if (usuario) {
        nombrePorUid[usuario.id] =
          usuario.nombre || "Usuario";
      }
    });

    return mensajes.map(mensaje => ({
      ...mensaje,

      remitenteNombre:
        nombrePorUid[mensaje.remitenteId] ||
        "Usuario",
    }));
  }

  // ==========================================
  // OBTENER O CREAR CONVERSACIÓN
  // ==========================================

  static async obtenerOCrearConversacion(uid1, uid2) {
    if (!uid1 || !uid2 || uid1 === uid2) {
      throw new Error("Participantes inválidos.");
    }

    let conversacion =
      await ConversacionRepository.obtenerConversacionEntre(
        uid1,
        uid2
      );

    if (!conversacion) {
      conversacion =
        await ConversacionRepository.crear(
          [uid1, uid2],
          "individual"
        );
    }

    return conversacion;
  }

  // ==========================================
  // OBTENER CONVERSACIONES DEL USUARIO
  // ==========================================

  static async obtenerConversaciones(uid) {
    const conversaciones =
      await ConversacionRepository.obtenerConversacionesDeUsuario(
        uid
      );

    const conversacionesConContenido =
      conversaciones.filter(conv => {
        if (conv.tipo === "grupal") return true;

        return conv.ultimoMensaje != null &&
          conv.ultimoMensaje !== "";
      });

    const ContactoRepository =
      require("../repositories/ContactoRepository");

    const conversacionesEnriquecidas =
      await Promise.all(
        conversacionesConContenido.map(async conv => {

          // Recuperar contadores de conversaciones antiguas.
          let cantidadNoLeidos = conv.noLeidos?.[uid];

          if (typeof cantidadNoLeidos !== "number") {
            cantidadNoLeidos =
              await MensajeRepository.contarNoLeidos(
                conv.id,
                uid,
                conv.tipo === "grupal"
              );
          }

          cantidadNoLeidos = Math.max(
            0,
            cantidadNoLeidos
          );

          const datosBase = {
            ...conv,
            cantidadNoLeidos,
          };

          // CONVERSACIONES GRUPALES
          if (conv.tipo === "grupal") {
            return {
              ...datosBase,
              esGrupo: true,
              cantidadMiembros:
                conv.participantes.length,
            };
          }

          // CONVERSACIONES INDIVIDUALES
          const otroParticipante =
            conv.participantes.find(p => p !== uid);

          if (!otroParticipante) {
            return datosBase;
          }

          const usuario =
            await UsuarioRepository.buscarPorId(
              otroParticipante
            );

          let contacto = null;

          try {
            contacto =
              await ContactoRepository.buscarPorDuenoYContacto(
                uid,
                otroParticipante
              );

          } catch (error) {
            console.warn(
              "No se pudo verificar contacto:",
              error.message
            );
          }

          let nombreMostrar = "Usuario";

          if (contacto?.nombrePersonalizado) {
            nombreMostrar =
              contacto.nombrePersonalizado;

          } else if (usuario) {
            const username = usuario.username;

            const esUsernameValido =
              typeof username === "string" &&
              username.trim() !== "" &&
              username.toLowerCase() !== "undefined";

            if (esUsernameValido) {
              nombreMostrar = `@${username}`;
            } else {
              nombreMostrar = [
                usuario.nombre,
                usuario.apellido,
              ].filter(Boolean).join(" ") || "Usuario";
            }
          }

          // CALCULAR ESTADO EN LÍNEA
          const ultimaConexion =
            usuario?.ultimaConexion || null;

          const ultimaActividad = ultimaConexion
            ? new Date(ultimaConexion).getTime()
            : 0;

          const tiempoTranscurrido =
            Date.now() - ultimaActividad;

          const enLinea =
            usuario?.enLinea === true &&
            tiempoTranscurrido >= 0 &&
            tiempoTranscurrido < 90000;

          return {
            ...datosBase,

            nombreMostrar,

            esContacto: !!contacto,

            esFavorito: contacto?.esFavorito === true,

            contacto: usuario ? {
              id: usuario.id,

              nombre: usuario.nombre,

              apellido: usuario.apellido || "",

              username: usuario.username,

              foto_url: usuario.foto_url || "",
<<<<<<< HEAD
              idioma:
                usuario.idiomaPredeterminado ||
                usuario.idioma_predeterminado ||
                usuario.idioma ||
                "Español",
=======

              idioma:
                usuario.idiomaPredeterminado ||
                "Español",

              enLinea,

              ultimaConexion,

>>>>>>> ff94f20 (Mejoras de Talkia: notificaciones, estado en linea, favoritos y videollamadas)
            } : null,
          };
        })
      );

    conversacionesEnriquecidas.sort((a, b) =>
      (b.fechaActualizacion || "").localeCompare(
        a.fechaActualizacion || ""
      )
    );

    return conversacionesEnriquecidas;
  }

  // ==========================================
  // MARCAR MENSAJES COMO LEÍDOS
  // ==========================================

  static async marcarComoLeidos(
    conversacionId,
    userId
  ) {
    const conversacion =
      await this.validarParticipante(
        conversacionId,
        userId
      );

    const actualizados =
      await MensajeRepository.marcarComoLeidos(
        conversacionId,
        userId
      );

    // Comprobar si todavía existen mensajes pendientes.
    const pendientes =
      await MensajeRepository.contarNoLeidos(
        conversacionId,
        userId,
        conversacion.tipo === "grupal"
      );

    if (pendientes === 0) {
      await ConversacionRepository.marcarConversacionComoLeida(
        conversacionId,
        userId
      );
    }

    return {
      ok: true,
      actualizados,
      cantidadNoLeidos: pendientes,
    };
  }

  // ==========================================
  // TOTAL DE MENSAJES NO LEÍDOS
  // ==========================================

<<<<<<< HEAD
    const remitente = await UsuarioRepository.buscarPorId(remitenteId);
    const idiomaOriginal =
      remitente?.idiomaPredeterminado ||
      remitente?.idioma_predeterminado ||
      remitente?.idioma ||
      "Español";

    const audioUrl = `/uploads/audios/${nombreArchivo}`;
=======
  static async obtenerTotalNoLeidos(userId) {
    const conversaciones =
      await this.obtenerConversaciones(userId);

    const total = conversaciones.reduce(
      (acumulado, conv) =>
        acumulado + (conv.cantidadNoLeidos || 0),
      0
    );

    return {
      total,
    };
  }

  // ==========================================
  // ENVIAR MENSAJE DE AUDIO
  // ==========================================

  static async enviarMensajeAudio({
    conversacionId,
    remitenteId,
    nombreArchivo,
  }) {
    if (!nombreArchivo) {
      throw new Error("No se recibió ningún audio.");
    }

    const conversacion =
      await this.validarParticipante(
        conversacionId,
        remitenteId
      );

    const remitente =
      await UsuarioRepository.buscarPorId(remitenteId);

    if (!remitente) {
      throw new Error("Remitente no encontrado.");
    }

    const idiomaOriginal =
      remitente.idiomaPredeterminado || "Español";

    const audioUrl =
      `/uploads/audios/${path.basename(nombreArchivo)}`;
>>>>>>> ff94f20 (Mejoras de Talkia: notificaciones, estado en linea, favoritos y videollamadas)

    const mensaje = new Mensaje({
      conversacionId,
      remitenteId,
      tipo: "audio",
      textoOriginal: null,
      idiomaOriginal,
      textoTraducido: {},
      audioUrl,
    });

    const mensajeGuardado =
      await MensajeRepository.guardar(mensaje);

    // Los audios también incrementan los no leídos.
    await ConversacionRepository.actualizarUltimoMensaje(
      conversacionId,
      "🎤 Nota de voz",
      {},
      remitenteId
    );

    // Notificar también los mensajes de audio.
    this.notificarDestinatarios({
      conversacion,
      conversacionId,
      remitenteId,
      remitente,
    }).catch(console.error);

    return mensajeGuardado;
  }

  // ==========================================
  // TRANSCRIBIR Y TRADUCIR AUDIO
  // ==========================================

  static async transcribirMensajeAudio({
    mensajeId,
    userId,
  }) {
    const docRef = db
      .collection("mensajes")
      .doc(mensajeId);

    const doc = await docRef.get();

    if (!doc.exists) {
      throw new Error("Mensaje no encontrado.");
    }

<<<<<<< HEAD
    const usuario = await UsuarioRepository.buscarPorId(userId);
    const remitente = await UsuarioRepository.buscarPorId(mensajeData.remitenteId);

    const idiomaDestino =
      usuario?.idiomaPredeterminado ||
      usuario?.idioma_predeterminado ||
      usuario?.idioma ||
      "Español";

    const idiomaOriginal =
      mensajeData.idiomaOriginal ||
      remitente?.idiomaPredeterminado ||
      remitente?.idioma_predeterminado ||
      remitente?.idioma ||
      "Español";

    console.log(
      `🎙️ Transcribiendo audio ${mensajeId} | Origen: ${idiomaOriginal} -> Destino (${userId}): ${idiomaDestino}`
    );

    // 1) Transcripción (se hace una sola vez y se reutiliza)
    let textoOriginal = mensajeData.textoOriginal || "";
=======
    const mensajeData = {
      id: doc.id,
      ...doc.data(),
    };

    await this.validarParticipante(
      mensajeData.conversacionId,
      userId
    );

    if (
      mensajeData.tipo !== "audio" ||
      !mensajeData.audioUrl
    ) {
      throw new Error("El mensaje no es un audio válido.");
    }

    const usuario =
      await UsuarioRepository.buscarPorId(userId);

    const idiomaDestino =
      usuario?.idiomaPredeterminado || "Español";

    const idiomaOriginal =
      mensajeData.idiomaOriginal || "Español";

    let textoOriginal =
      mensajeData.textoOriginal || "";

>>>>>>> ff94f20 (Mejoras de Talkia: notificaciones, estado en linea, favoritos y videollamadas)
    if (!textoOriginal) {
      const nombreArchivo =
        path.basename(mensajeData.audioUrl);

      const rutaAbsolutaAudio = path.join(
        __dirname,
        "../../uploads/audios",
        nombreArchivo
      );

      textoOriginal =
        await TranscripcionService.transcribirAudio(
          rutaAbsolutaAudio,
          idiomaOriginal
        );

      if (!textoOriginal) {
        throw new Error(
          "No se pudo transcribir el audio."
        );
      }
    }

<<<<<<< HEAD
    // 2) Traducción al idioma de quien pidió la transcripción
    const textoTraducido = { ...(mensajeData.textoTraducido || {}) };
    let errorTraduccion = null;

    if (!TraduccionService.mismoIdioma(idiomaDestino, idiomaOriginal)) {
      const existente = (textoTraducido[idiomaDestino] || "").trim();

      // Se vuelve a traducir si no hay traducción, o si lo guardado es idéntico al
      // original (señal de una traducción fallida guardada por error antes).
      const necesitaTraducir = !existente || existente === textoOriginal.trim();

      if (necesitaTraducir) {
        try {
          const textoConDiccionario = await DiccionarioService.aplicarDiccionario(
            textoOriginal,
            mensajeData.remitenteId,
            userId
          );
          const traduccion = await TraduccionService.traducirEstricto(
            textoConDiccionario,
            idiomaDestino,
            idiomaOriginal
          );
          if (traduccion && traduccion.trim() !== "") {
            textoTraducido[idiomaDestino] = traduccion;
          }
        } catch (e) {
          console.error("❌ Falló la traducción del audio:", e.message);
          errorTraduccion = e;
        }
      }
=======
    const textoTraducido = {
      ...(mensajeData.textoTraducido || {}),
    };

    if (
      idiomaDestino !== idiomaOriginal &&
      !textoTraducido[idiomaDestino]
    ) {
      const textoConDiccionario =
        await DiccionarioService.aplicarDiccionario(
          textoOriginal,
          mensajeData.remitenteId,
          userId
        );

      textoTraducido[idiomaDestino] =
        await TraduccionService.traducir(
          textoConDiccionario,
          idiomaDestino,
          idiomaOriginal
        );
>>>>>>> ff94f20 (Mejoras de Talkia: notificaciones, estado en linea, favoritos y videollamadas)
    }

    // 3) Guardamos lo que sí se logró (la transcripción no se pierde si la traducción falla)
    const actualizacion = {
      textoOriginal,
      idiomaOriginal,
      textoTraducido,
    };

    await docRef.update(actualizacion);

    if (errorTraduccion) {
      throw new Error("Se transcribió el audio, pero no se pudo traducir. Intenta de nuevo.");
    }

    return {
      ...mensajeData,
      ...actualizacion,
    };
  }

  // ==========================================
  // CREAR GRUPO
  // ==========================================

  static async crearGrupo({
    nombre,
    creadorId,
    participantes,
  }) {
    if (typeof nombre !== "string" || !nombre.trim()) {
      throw new Error(
        "El nombre del grupo es obligatorio."
      );
    }

    if (!Array.isArray(participantes) || !creadorId) {
      throw new Error("Participantes inválidos.");
    }

    const usuarios = [
      ...new Set([creadorId, ...participantes])
    ];

    if (usuarios.length < 3) {
      throw new Error(
        "Un grupo necesita mínimo 3 participantes."
      );
    }

    const verificaciones = await Promise.all(
      usuarios.map(uid =>
        UsuarioRepository.buscarPorId(uid)
      )
    );

    const inexistentes = usuarios.filter(
      (uid, i) => !verificaciones[i]
    );

    if (inexistentes.length > 0) {
      throw new Error(
        `Usuarios no encontrados: ${inexistentes.join(", ")}`
      );
    }

    return ConversacionRepository.crearGrupo({
      nombre: nombre.trim(),
      creadorId,
      participantes: usuarios,
    });
  }

  // ==========================================
  // ELIMINAR CONVERSACIÓN VACÍA
  // ==========================================

  static async eliminarSiEstaVacia(conversacionId) {
    const conversacion =
      await ConversacionRepository.obtenerPorId(
        conversacionId
      );

    if (!conversacion) return;

    if (conversacion.tipo !== "individual") {
      return;
    }

    const ultimoMensaje =
      await MensajeRepository.obtenerUltimoDeConversacion(
        conversacionId
      );

    if (!ultimoMensaje && !conversacion.ultimoMensaje) {
      await ConversacionRepository.eliminar(
        conversacionId
      );
    }
  }

  // ==========================================
  // OBTENER PARTICIPANTES DEL GRUPO
  // ==========================================

  static async obtenerParticipantes(conversacionId) {
    const conversacion =
      await ConversacionRepository.obtenerPorId(
        conversacionId
      );

    if (!conversacion) {
      throw new Error("Conversación no encontrada.");
    }

    if (conversacion.tipo !== "grupal") {
      throw new Error(
        "Esta conversación no es un grupo."
      );
    }

    const participantes = await Promise.all(
      conversacion.participantes.map(async uid => {

        const usuario =
          await UsuarioRepository.buscarPorId(uid);

        if (!usuario) return null;

        return {
          id: usuario.id,
          nombre: usuario.nombre,
          apellido: usuario.apellido || "",
          username: usuario.username,
          foto_url: usuario.foto_url || "",
<<<<<<< HEAD
          idiomaPredeterminado:
            usuario.idiomaPredeterminado ||
            usuario.idioma_predeterminado ||
            usuario.idioma ||
            "Español",
          esCreador: usuario.id === conversacion.creadorId,
=======

          idiomaPredeterminado:
            usuario.idiomaPredeterminado || "Español",

          esCreador:
            usuario.id === conversacion.creadorId,
>>>>>>> ff94f20 (Mejoras de Talkia: notificaciones, estado en linea, favoritos y videollamadas)
        };
      })
    );

    return participantes.filter(p => p !== null);
  }

<<<<<<< HEAD
  static async vaciarConversacion(conversacionId, userId = null) {
    const conversacion = await ConversacionRepository.obtenerPorId(conversacionId);
    if (!conversacion) throw new Error("Conversación no encontrada");

    if (userId) {
      return await MensajeRepository.ocultarTodosDeConversacionParaUsuario(
        conversacionId,
        userId
      );
    }

    const eliminados = await MensajeRepository.eliminarPorConversacion(conversacionId);
    await ConversacionRepository.actualizarUltimoMensaje(conversacionId, "", {});
=======
  // ==========================================
  // VACIAR CONVERSACIÓN
  // ==========================================

  static async vaciarConversacion(conversacionId) {
    const conversacion =
      await ConversacionRepository.obtenerPorId(
        conversacionId
      );

    if (!conversacion) {
      throw new Error("Conversación no encontrada.");
    }

    const eliminados =
      await MensajeRepository.eliminarPorConversacion(
        conversacionId
      );

    // Reiniciar último mensaje y contadores.
    await ConversacionRepository.reiniciarConversacion(
      conversacionId
    );

>>>>>>> ff94f20 (Mejoras de Talkia: notificaciones, estado en linea, favoritos y videollamadas)
    return eliminados;
  }

  // ==========================================
  // ELIMINAR MENSAJE
  // ==========================================

  static async eliminarMensaje(
    mensajeId,
    userId,
    paraTodos = false
  ) {
    const mensaje =
      await MensajeRepository.obtenerPorId(mensajeId);

    if (!mensaje) {
      throw new Error("Mensaje no encontrado.");
    }

    if (!userId) {
      throw new Error("Usuario no autorizado.");
    }

    await this.validarParticipante(
      mensaje.conversacionId,
      userId
    );

    // ELIMINAR PARA TODOS
    if (paraTodos === true) {
      if (mensaje.remitenteId !== userId) {
        throw new Error(
          "Solo puedes eliminar tus propios mensajes para todos."
        );
      }

      const diferencia =
        Date.now() - new Date(mensaje.fecha).getTime();

      if (
        !Number.isFinite(diferencia) ||
        diferencia < 0 ||
        diferencia >= 300000
      ) {
        throw new Error(
          "El tiempo para eliminar el mensaje ha terminado."
        );
      }

      await MensajeRepository.eliminarPorId(
        mensajeId
      );

      const ultimo =
        await MensajeRepository.obtenerUltimoDeConversacion(
          mensaje.conversacionId
        );

      if (ultimo) {
        await ConversacionRepository.actualizarUltimoMensaje(
          mensaje.conversacionId,

          ultimo.tipo === "audio"
            ? "🎤 Nota de voz"
            : ultimo.textoOriginal || "",

          ultimo.textoTraducido || {}
        );
      } else {
        await ConversacionRepository.reiniciarConversacion(
          mensaje.conversacionId
        );
      }

    } else {
      // ELIMINAR SOLO PARA MÍ
      await MensajeRepository.ocultarParaUsuario(
        mensajeId,
        userId
      );
    }

    return {
      ok: true,
    };
  }
}

module.exports = ChatService;
