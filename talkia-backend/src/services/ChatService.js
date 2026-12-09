const path = require("path");
const db = require("../config/firebase");
const MensajeRepository = require("../repositories/MensajeRepository");
const ConversacionRepository = require("../repositories/ConversacionRepository");
const UsuarioRepository = require("../repositories/UsuarioRepository");
const TraduccionService = require("./TraduccionService");
const TranscripcionService = require("./TranscripcionService");
const Mensaje = require("../models/Mensaje");
const DiccionarioService = require("./DiccionarioService");

class ChatService {
  // ─── ENVIAR MENSAJE (texto) — sirve para 1 a 1 Y grupos ───
  static async enviarMensaje({ conversacionId, remitenteId, texto }) {
    const conversacion = await ConversacionRepository.obtenerPorId(conversacionId);
    if (!conversacion) throw new Error("Conversación no encontrada");

    const remitente = await UsuarioRepository.buscarPorId(remitenteId);
    const idiomaOriginal =
      remitente?.idiomaPredeterminado ||
      remitente?.idioma_predeterminado ||
      remitente?.idioma ||
      "Español";

    const traducciones = await ChatService.calcularTraducciones({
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

    const mensajeGuardado = await MensajeRepository.guardar(mensaje);

    await ConversacionRepository.actualizarUltimoMensaje(conversacionId, texto, traducciones);

    return mensajeGuardado;
  }

  // ─── TRADUCCIONES PARA LOS DESTINATARIOS ────────────────
    static async calcularTraducciones({ texto, idiomaOriginal, participantes, remitenteId }) {
    const otrosUids = participantes.filter(uid => uid !== remitenteId);
    if (otrosUids.length === 0) return {};

    const otros = await Promise.all(
      otrosUids.map(uid => UsuarioRepository.buscarPorId(uid))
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
    for (const [idioma, uidRepresentante] of Object.entries(representantePorIdioma)) {
      try {
        // Aplicar diccionario (por si el remitente tiene palabras personalizadas para este usuario)
        const textoConDiccionario = await DiccionarioService.aplicarDiccionario(
          texto, remitenteId, uidRepresentante
        );

        // Traducir
        const traduccion = await TraduccionService.traducir(
          textoConDiccionario, idioma, idiomaOriginal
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

  // ─── OBTENER MENSAJES DE UNA CONVERSACIÓN ───────────────
  // 👇 AHORA recibe userId y lo propaga al repositorio para filtrar ocultos
  static async obtenerMensajes(conversacionId, limit = 50, userId = null) {
    const mensajes = await MensajeRepository.obtenerPorConversacion(
      conversacionId,
      limit,
      userId
    );
    const invertidos = mensajes.reverse();

    const uids = [...new Set(invertidos.map(m => m.remitenteId))];
    const usuarios = await Promise.all(
      uids.map(uid => UsuarioRepository.buscarPorId(uid))
    );
    const nombrePorUid = {};
    usuarios.forEach(u => { if (u) nombrePorUid[u.id] = u.nombre; });

    return invertidos.map(m => ({
      ...m,
      remitenteNombre: nombrePorUid[m.remitenteId] || "Usuario",
    }));
  }

  // ─── OBTENER O CREAR CONVERSACIÓN (1 a 1) ───────────────
  static async obtenerOCrearConversacion(uid1, uid2) {
    let conversacion = await ConversacionRepository.obtenerConversacionEntre(uid1, uid2);
    if (!conversacion) {
      conversacion = await ConversacionRepository.crear([uid1, uid2], "individual");
    }
    return conversacion;
  }

  // ─── OBTENER CONVERSACIONES DE UN USUARIO ───────────────
  static async obtenerConversaciones(uid) {
    const conversaciones = await ConversacionRepository.obtenerConversacionesDeUsuario(uid);

    const conversacionesConContenido = conversaciones.filter((conv) => {
      if (conv.tipo === "grupal") return true;
      return conv.ultimoMensaje != null && conv.ultimoMensaje !== "";
    });

    const ContactoRepository = require("../repositories/ContactoRepository");

    const conversacionesEnriquecidas = await Promise.all(
      conversacionesConContenido.map(async (conv) => {
        if (conv.tipo === "grupal") {
          return {
            ...conv,
            esGrupo: true,
            cantidadMiembros: conv.participantes.length,
          };
        }

        const otroParticipante = conv.participantes.find(p => p !== uid);
        if (otroParticipante) {
          const usuario = await UsuarioRepository.buscarPorId(otroParticipante);

          let contacto = null;
          try {
            contacto = await ContactoRepository.buscarPorDuenoYContacto(
              uid,
              otroParticipante
            );
          } catch (e) {
            console.log("⚠️ No se pudo verificar contacto:", e.message);
          }

          let nombreMostrar;
          if (contacto) {
            nombreMostrar = contacto.nombrePersonalizado;
          } else if (usuario) {
            const username = usuario.username;
            const esUsernameValido = username &&
              username.trim() !== "" &&
              username.toLowerCase() !== "undefined";

            if (esUsernameValido) {
              nombreMostrar = `@${username}`;
            } else {
              const nombreCompleto = `@${usuario.nombre || ""} ${usuario.apellido || ""}`.trim();
              nombreMostrar = nombreCompleto || "Usuario";
            }
          } else {
            nombreMostrar = "Usuario";
          }

          return {
            ...conv,
            nombreMostrar,
            esContacto: !!contacto,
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
            } : null,
          };
        }
        return conv;
      })
    );

    return conversacionesEnriquecidas;
  }

  // ─── MARCAR MENSAJES COMO LEÍDOS ────────────────────────
  static async marcarComoLeidos(conversacionId, userId) {
    await MensajeRepository.marcarComoLeidos(conversacionId, userId);
  }

  // ─── ENVIAR MENSAJE DE AUDIO (SOLO GUARDA EL AUDIO) ───────
  static async enviarMensajeAudio({ conversacionId, remitenteId, nombreArchivo }) {
    const conversacion = await ConversacionRepository.obtenerPorId(conversacionId);
    if (!conversacion) throw new Error("Conversación no encontrada");

    const remitente = await UsuarioRepository.buscarPorId(remitenteId);
    const idiomaOriginal =
      remitente?.idiomaPredeterminado ||
      remitente?.idioma_predeterminado ||
      remitente?.idioma ||
      "Español";

    const audioUrl = `/uploads/audios/${nombreArchivo}`;

    const mensaje = new Mensaje({
      conversacionId,
      remitenteId,
      tipo: "audio",
      textoOriginal: null,
      idiomaOriginal,
      textoTraducido: {},
      audioUrl,
    });

    const mensajeGuardado = await MensajeRepository.guardar(mensaje);

    await ConversacionRepository.actualizarUltimoMensaje(
      conversacionId,
      "🎤 Nota de voz",
      {}
    );

    return mensajeGuardado;
  }

  // ─── TRANSCRIBIR Y TRADUCIR AUDIO BAJO DEMANDA ──────────
  static async transcribirMensajeAudio({ mensajeId, userId }) {
    const docRef = db.collection("mensajes").doc(mensajeId);
    const doc = await docRef.get();
    if (!doc.exists) throw new Error("Mensaje no encontrado");

    const mensajeData = { id: doc.id, ...doc.data() };
    if (mensajeData.tipo !== "audio" || !mensajeData.audioUrl) {
      throw new Error("El mensaje no es un audio válido");
    }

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

    let textoOriginal = mensajeData.textoOriginal || "";
    if (!textoOriginal) {
      const nombreArchivo = path.basename(mensajeData.audioUrl);
      const rutaAbsolutaAudio = path.join(
        __dirname,
        "../../uploads/audios",
        nombreArchivo
      );
      textoOriginal = await TranscripcionService.transcribirAudio(
        rutaAbsolutaAudio,
        idiomaOriginal
      );
      if (!textoOriginal) {
        throw new Error("No se pudo transcribir el audio");
      }
    }

    const textoTraducido = { ...(mensajeData.textoTraducido || {}) };
    let errorTraduccion = null;

    if (!TraduccionService.mismoIdioma(idiomaDestino, idiomaOriginal)) {
      const existente = (textoTraducido[idiomaDestino] || "").trim();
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
    }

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

  // ─── CREAR GRUPO ────────────────────────────────────────
  static async crearGrupo({ nombre, creadorId, participantes, nombreArchivoFoto = null }) {
    if (!nombre || nombre.trim() === "") {
      throw new Error("El nombre del grupo es obligatorio.");
    }
    if (!Array.isArray(participantes) || participantes.length < 3) {
      throw new Error("Un grupo necesita mínimo 3 participantes.");
    }

    const verificaciones = await Promise.all(
      participantes.map(uid => UsuarioRepository.buscarPorId(uid))
    );
    const inexistentes = participantes.filter((uid, i) => !verificaciones[i]);
    if (inexistentes.length > 0) {
      throw new Error(`Usuarios no encontrados: ${inexistentes.join(", ")}`);
    }

    if (!participantes.includes(creadorId)) {
      participantes.push(creadorId);
    }

    return await ConversacionRepository.crearGrupo({
      nombre: nombre.trim(),
      creadorId,
      participantes,
      fotoUrl: nombreArchivoFoto
        ? `/uploads/fotos_perfil_grupo/${nombreArchivoFoto}`
        : "",
    });
  }

  static async eliminarSiEstaVacia(conversacionId) {
    const conversacion = await ConversacionRepository.obtenerPorId(conversacionId);
    if (!conversacion) return;

    if (
      conversacion.tipo === "individual" &&
      (!conversacion.ultimoMensaje || conversacion.ultimoMensaje === "")
    ) {
      await ConversacionRepository.eliminar(conversacionId);
    }
  }

  static async obtenerParticipantes(conversacionId) {
    const conversacion = await ConversacionRepository.obtenerPorId(conversacionId);
    if (!conversacion) throw new Error("Conversación no encontrada");

    if (conversacion.tipo !== "grupal") {
      throw new Error("Esta conversación no es un grupo");
    }

    const participantes = await Promise.all(
      conversacion.participantes.map(async (uid) => {
        const usuario = await UsuarioRepository.buscarPorId(uid);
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
    return eliminados;
  }

  // ─── ELIMINAR MENSAJE PARA TODOS ────────────────────────
  static async eliminarMensaje(mensajeId) {
    await MensajeRepository.eliminarPorId(mensajeId);
  }

  // 👇 NUEVO: eliminar (ocultar) un mensaje solo para un usuario
  static async ocultarMensajeParaUsuario(mensajeId, userId) {
    if (!mensajeId || !userId) {
      throw new Error("Se requiere mensajeId y userId");
    }
    await MensajeRepository.ocultarParaUsuario(mensajeId, userId);
  }

  // ─── EDITAR DATOS DEL GRUPO (nombre y/o foto) ───────────
  static async editarGrupo(conversacionId, { nombre, nombreArchivoFoto }) {
    const conversacion = await ConversacionRepository.obtenerPorId(conversacionId);
    if (!conversacion) throw new Error("Grupo no encontrado");
    if (conversacion.tipo !== "grupal") throw new Error("Esta conversación no es un grupo");

    const cambios = {};
    if (nombre && nombre.trim() !== "") cambios.nombre = nombre.trim();
    if (nombreArchivoFoto) cambios.foto_url = `/uploads/fotos_perfil_grupo/${nombreArchivoFoto}`;

    if (Object.keys(cambios).length === 0) {
      throw new Error("No hay cambios para actualizar.");
    }

    return await ConversacionRepository.actualizarDatosGrupo(conversacionId, cambios);
  }

  // ─── AGREGAR PARTICIPANTE AL GRUPO ──────────────────────
  static async agregarParticipanteGrupo(conversacionId, uid) {
    const conversacion = await ConversacionRepository.obtenerPorId(conversacionId);
    if (!conversacion) throw new Error("Grupo no encontrado");
    if (conversacion.tipo !== "grupal") throw new Error("Esta conversación no es un grupo");

    const usuario = await UsuarioRepository.buscarPorId(uid);
    if (!usuario) throw new Error("Usuario no encontrado");

    if (conversacion.participantes.includes(uid)) {
      throw new Error("El usuario ya está en el grupo");
    }

    await ConversacionRepository.agregarParticipante(conversacionId, uid);
    return await ConversacionRepository.obtenerPorId(conversacionId);
  }

  // ─── ELIMINAR PARTICIPANTE DEL GRUPO ────────────────────
  static async eliminarParticipanteGrupo(conversacionId, uid) {
    const conversacion = await ConversacionRepository.obtenerPorId(conversacionId);
    if (!conversacion) throw new Error("Grupo no encontrado");
    if (conversacion.tipo !== "grupal") throw new Error("Esta conversación no es un grupo");

    await ConversacionRepository.quitarParticipante(conversacionId, uid);
    return await ConversacionRepository.obtenerPorId(conversacionId);
  }
}

module.exports = ChatService;