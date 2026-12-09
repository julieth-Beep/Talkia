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
  static idiomaUsuario(usuario) {
    return usuario?.idiomaPredeterminado || usuario?.idioma_predeterminado || usuario?.idioma || "Español";
  }

  // ==========================================
  // VALIDAR PARTICIPANTE
  // ==========================================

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
    tipoMensaje = "texto",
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
            remitenteId,
            tipoMensaje,
            esGrupo: conversacion.tipo === "grupal",
            nombreGrupo: conversacion.nombre || "",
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
      this.idiomaUsuario(remitente);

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

    if (otrosUids.length === 0) return {};

    const otros = await Promise.all(
      otrosUids.map(uid =>
        UsuarioRepository.buscarPorId(uid)
      )
    );

    const representantePorIdioma = {};

    otros.forEach(usuario => {
      if (!usuario) return; // Ignorar si el usuario no existe

      const idioma =
        usuario.idiomaPredeterminado ||
        usuario.idioma_predeterminado ||
        usuario.idioma ||
        "Español";

      // Si el idioma es diferente al del remitente y no hemos guardado un representante para este idioma
      if (idioma !== idiomaOriginal && !representantePorIdioma[idioma]) {
        representantePorIdioma[idioma] = usuario.id;
      }
    });

    const traducciones = {};

    for (const [idioma, uidRepresentante] of
      Object.entries(representantePorIdioma)) {

      if (idioma === idiomaOriginal) continue;

      try {
        // Aplicar diccionario (por si el remitente tiene palabras personalizadas para este usuario)
        const textoConDiccionario =
          await DiccionarioService.aplicarDiccionario(
            texto,
            remitenteId,
            uidRepresentante
          );

        // Traducir
        const traduccion =
          await TraduccionService.traducir(
            textoConDiccionario,
            idioma,
            idiomaOriginal
          );

        if (traduccion && traduccion.trim() !== "") {
          traducciones[idioma] = traduccion;
        }
      } catch (error) {
        console.error(`❌ Error traduciendo a ${idioma} en grupo:`, error.message);
        // Si falla un idioma, continuamos con los demás en lugar de romper todo el mensaje
      }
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

            esFavorito: (contacto?.favorito ?? contacto?.esFavorito) === true,

            contacto: usuario ? {
              id: usuario.id,

              nombre: usuario.nombre,

              apellido: usuario.apellido || "",

              username: usuario.username,

              foto_url: usuario.foto_url || "",
              idioma:
                usuario.idiomaPredeterminado ||
                usuario.idioma_predeterminado ||
                usuario.idioma ||
                "Español",

              enLinea,
              ultimaConexion,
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
      this.idiomaUsuario(remitente);

    const audioUrl =
      `/uploads/audios/${path.basename(nombreArchivo)}`;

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
      tipoMensaje: "audio",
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

    const remitente = await UsuarioRepository.buscarPorId(mensajeData.remitenteId);
    const idiomaDestino = this.idiomaUsuario(usuario);

    // 👇 El idioma original viene del remitente. Si por alguna razón no está, usamos Español.
    const idiomaOriginal =
      mensajeData.idiomaOriginal || this.idiomaUsuario(remitente) || "Español";

    let textoOriginal =
      mensajeData.textoOriginal || "";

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

    const textoTraducido = { ...(mensajeData.textoTraducido || {}) };
    let errorTraduccion = null;

    // Si el idioma de destino es diferente al original, traducimos.
    if (!TraduccionService.mismoIdioma(idiomaDestino, idiomaOriginal)) {
      
      // Verificamos si ya existe una traducción VÁLIDA
      // (Que no sea igual al texto original)
      const existente = (textoTraducido[idiomaDestino] || "").trim();
      const esTraduccionValida = existente !== "" && existente !== textoOriginal.trim();
      
      if (!esTraduccionValida) {
        try {
          const textoConDiccionario = await DiccionarioService.aplicarDiccionario(
            textoOriginal,
            mensajeData.remitenteId,
            userId
          );

          // 👇 Usamos traducirEstricto para que lance error si MyMemory falla,
          // y no guarde una falsa traducción que sea igual al texto original.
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
    }

    const actualizacion = {
      textoOriginal,
      idiomaOriginal,
      textoTraducido,
    };

    await docRef.update(actualizacion);

    // Si la traducción falló (ej: MyMemory se cayó o la API key expiró), 
    // lanzamos el error para que el usuario sepa que el texto original se guardó,
    // pero que la traducción no se pudo hacer en ese momento.
    if (errorTraduccion) {
      throw new Error("Se transcribió el audio, pero no se pudo traducir. Intenta de nuevo.");
    }

    return {
      ...mensajeData,
      ...actualizacion,
    };
  }

  // ==========================================
  // CREAR GRUPO (con soporte para foto)
  // ==========================================

  static async crearGrupo({
    nombre,
    creadorId,
    participantes,
    nombreArchivoFoto = null,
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
      fotoUrl: nombreArchivoFoto
        ? `/uploads/fotos_perfil_grupo/${nombreArchivoFoto}`
        : "",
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
          idiomaPredeterminado:
            usuario.idiomaPredeterminado ||
            usuario.idioma_predeterminado ||
            usuario.idioma ||
            "Español",
          esCreador: usuario.id === conversacion.creadorId,
        };
      })
    );

    return participantes.filter(p => p !== null);
  }

  static async vaciarConversacion(conversacionId, userId) {
    if (!userId) throw new Error("Usuario no autorizado.");
    await this.validarParticipante(conversacionId, userId);
    const afectados = await MensajeRepository.ocultarTodosDeConversacionParaUsuario(conversacionId, userId);
    await ConversacionRepository.marcarConversacionComoLeida(conversacionId, userId);
    return afectados;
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

  // ==========================================
  // EDITAR DATOS DEL GRUPO (nombre y/o foto)
  // ==========================================

  static async editarGrupo(
    conversacionId,
    { nombre, nombreArchivoFoto },
    userId
  ) {
    const conversacion =
      await ConversacionRepository.obtenerPorId(
        conversacionId
      );

    if (!conversacion) throw new Error("Grupo no encontrado");
    if (conversacion.tipo !== "grupal") throw new Error("Esta conversación no es un grupo");

    // Solo el creador puede editar el grupo.
    if (userId && conversacion.creadorId !== userId) {
      throw new Error("Solo el creador puede editar el grupo.");
    }

    const cambios = {};
    if (nombre && nombre.trim() !== "") cambios.nombre = nombre.trim();
    if (nombreArchivoFoto) cambios.foto_url = `/uploads/fotos_perfil_grupo/${nombreArchivoFoto}`;

    if (Object.keys(cambios).length === 0) {
      throw new Error("No hay cambios para actualizar.");
    }

    return await ConversacionRepository.actualizarDatosGrupo(conversacionId, cambios);
  }

  // ==========================================
  // AGREGAR PARTICIPANTE AL GRUPO
  // ==========================================

  static async agregarParticipanteGrupo(
    conversacionId,
    nuevoUid,
    userId
  ) {
    const conversacion =
      await ConversacionRepository.obtenerPorId(
        conversacionId
      );

    if (!conversacion) throw new Error("Grupo no encontrado");
    if (conversacion.tipo !== "grupal") throw new Error("Esta conversación no es un grupo");

    // Solo el creador puede agregar participantes.
    if (userId && conversacion.creadorId !== userId) {
      throw new Error("Solo el creador puede agregar participantes.");
    }

    const usuario = await UsuarioRepository.buscarPorId(nuevoUid);
    if (!usuario) throw new Error("Usuario no encontrado");

    if (conversacion.participantes.includes(nuevoUid)) {
      throw new Error("El usuario ya está en el grupo");
    }

    await ConversacionRepository.agregarParticipante(conversacionId, nuevoUid);
    return await ConversacionRepository.obtenerPorId(conversacionId);
  }

  // ==========================================
  // ELIMINAR PARTICIPANTE DEL GRUPO
  // ==========================================

  static async eliminarParticipanteGrupo(
    conversacionId,
    uidAEliminar,
    userId
  ) {
    const conversacion =
      await ConversacionRepository.obtenerPorId(
        conversacionId
      );

    if (!conversacion) throw new Error("Grupo no encontrado");
    if (conversacion.tipo !== "grupal") throw new Error("Esta conversación no es un grupo");

    // Solo el creador puede eliminar participantes (o el propio usuario puede salir).
    const esCreador = userId && conversacion.creadorId === userId;
    const esPropio = uidAEliminar === userId;

    if (!esCreador && !esPropio) {
      throw new Error("No tienes permiso para eliminar a este participante.");
    }

    await ConversacionRepository.quitarParticipante(conversacionId, uidAEliminar);
    return await ConversacionRepository.obtenerPorId(conversacionId);
  }
}

module.exports = ChatService;