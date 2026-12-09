const ChatService = require("../services/ChatService");
const fs = require("fs");

// ==========================================
// MANEJO DE ERRORES
// ==========================================

function responderError(res, error) {
  const mensaje = error.message || "Error interno.";

  console.error("Error en ChatController:", mensaje);

  if (
    mensaje.includes("RESOURCE_EXHAUSTED") ||
    mensaje.includes("Quota exceeded")
  ) {
    return res.status(503).json({
      error: "Límite de uso de Firebase alcanzado.",
    });
  }

  if (
    mensaje.includes("no autorizado") ||
    mensaje.includes("No autorizado") ||
    mensaje.includes("no pertenece") ||
    mensaje.includes("Solo puedes")
  ) {
    return res.status(403).json({
      error: mensaje,
    });
  }

  if (
    mensaje.includes("no encontrado") ||
    mensaje.includes("no encontrada")
  ) {
    return res.status(404).json({
      error: mensaje,
    });
  }

  return res.status(400).json({
    error: mensaje,
  });
}

// ==========================================
// VALIDAR USUARIO AUTENTICADO
// ==========================================

function obtenerUsuarioAutenticado(req, res) {
  const uid = req.usuario?.uid;

  if (!uid) {
    res.status(401).json({
      error: "Debes iniciar sesión.",
    });

    return null;
  }

  return uid;
}

class ChatController {

  // ==========================================
  // ENVIAR MENSAJE DE TEXTO
  // ==========================================

  static async enviarMensaje(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const {
        conversacionId,
        remitenteId,
        texto,
      } = req.body;

      if (
        !conversacionId ||
        typeof texto !== "string" ||
        !texto.trim()
      ) {
        return res.status(400).json({
          error: "Faltan datos requeridos.",
        });
      }

      if (remitenteId && remitenteId !== uid) {
        return res.status(403).json({
          error: "No puedes enviar mensajes como otro usuario.",
        });
      }

      const mensaje = await ChatService.enviarMensaje({
        conversacionId,
        remitenteId: uid,
        texto: texto.trim(),
      });

      return res.status(201).json(mensaje);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // OBTENER MENSAJES
  // ==========================================

  static async obtenerMensajes(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { conversacionId } = req.params;
      const { limit, antes } = req.query;

      const limite = Math.min(
        200,
        Math.max(1, parseInt(limit, 10) || 50)
      );

      if (
        antes &&
        !Number.isFinite(Date.parse(antes))
      ) {
        return res.status(400).json({
          error: "Fecha de paginación inválida.",
        });
      }

      const mensajes = await ChatService.obtenerMensajes(
        conversacionId,
        limite,
        uid,
        antes || null
      );

      return res.status(200).json(mensajes);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // OBTENER O CREAR CONVERSACIÓN
  // ==========================================

  static async obtenerOCrearConversacion(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { uid1, uid2 } = req.body;

      if (!uid1 || !uid2 || uid1 === uid2) {
        return res.status(400).json({
          error: "Se requieren dos usuarios diferentes.",
        });
      }

      if (uid !== uid1 && uid !== uid2) {
        return res.status(403).json({
          error: "No autorizado.",
        });
      }

      const conversacion =
        await ChatService.obtenerOCrearConversacion(
          uid1,
          uid2
        );

      return res.status(200).json(conversacion);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // OBTENER CONVERSACIONES
  // ==========================================

  static async obtenerConversaciones(req, res) {
    try {
      const usuarioId =
        obtenerUsuarioAutenticado(req, res);

      if (!usuarioId) return;

      const { uid } = req.params;

      if (uid !== usuarioId) {
        return res.status(403).json({
          error: "No puedes consultar conversaciones de otro usuario.",
        });
      }

      const conversaciones =
        await ChatService.obtenerConversaciones(uid);

      return res.status(200).json(conversaciones);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // MARCAR MENSAJES COMO LEÍDOS
  // ==========================================

  static async marcarComoLeidos(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { conversacionId } = req.params;
      const { userId } = req.body;

      if (userId && userId !== uid) {
        return res.status(403).json({
          error: "No autorizado.",
        });
      }

      const resultado =
        await ChatService.marcarComoLeidos(
          conversacionId,
          uid
        );

      return res.status(200).json({
        ...resultado,
        message: "Mensajes marcados como leídos.",
      });

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // TOTAL DE MENSAJES NO LEÍDOS
  // ==========================================

  static async obtenerTotalNoLeidos(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const resultado =
        await ChatService.obtenerTotalNoLeidos(uid);

      return res.status(200).json(resultado);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // ENVIAR MENSAJE DE AUDIO
  // ==========================================

  static async enviarMensajeAudio(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const {
        conversacionId,
        remitenteId,
      } = req.body;

      if (!conversacionId || !req.file) {
        return res.status(400).json({
          error: "Faltan datos o el archivo de audio.",
        });
      }

      if (remitenteId && remitenteId !== uid) {
        return res.status(403).json({
          error: "No autorizado.",
        });
      }

      const mensaje =
        await ChatService.enviarMensajeAudio({
          conversacionId,
          remitenteId: uid,
          nombreArchivo: req.file.filename,
        });

      return res.status(201).json(mensaje);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // TRANSCRIBIR Y TRADUCIR AUDIO
  // ==========================================

  static async transcribirMensajeAudio(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { mensajeId } = req.params;
      const { userId } = req.body;

      if (!mensajeId) {
        return res.status(400).json({
          error: "Se requiere mensajeId.",
        });
      }

      if (userId && userId !== uid) {
        return res.status(403).json({
          error: "No autorizado.",
        });
      }

      const mensajeActualizado =
        await ChatService.transcribirMensajeAudio({
          mensajeId,
          userId: uid,
        });

      return res.status(200).json(
        mensajeActualizado
      );

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // CREAR GRUPO (con soporte para foto)
  // ==========================================

  static async crearGrupo(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) {
        if (req.file) fs.unlink(req.file.path, () => {});
        return;
      }

      let { nombre, creadorId, participantes } = req.body;

      // En multipart los participantes llegan como string JSON
      if (typeof participantes === "string") {
        try {
          participantes = JSON.parse(participantes);
        } catch (_) {
          participantes = [];
        }
      }

      if (creadorId && creadorId !== uid) {
        if (req.file) fs.unlink(req.file.path, () => {});
        return res.status(403).json({
          error: "No autorizado.",
        });
      }

      if (
        typeof nombre !== "string" ||
        !nombre.trim() ||
        !Array.isArray(participantes)
      ) {
        if (req.file) fs.unlink(req.file.path, () => {});
        return res.status(400).json({
          error: "Nombre o participantes inválidos.",
        });
      }

      const nombreArchivoFoto = req.file ? req.file.filename : null;

      const grupo = await ChatService.crearGrupo({
        nombre: nombre.trim(),
        creadorId: uid,
        participantes,
        nombreArchivoFoto,
      });

      return res.status(201).json(grupo);

    } catch (error) {
      if (req.file) fs.unlink(req.file.path, () => {});
      return responderError(res, error);
    }
  }

  // ==========================================
  // ELIMINAR CONVERSACIÓN VACÍA
  // ==========================================

  static async eliminarSiEstaVacia(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { conversacionId } = req.params;

      await ChatService.validarParticipante(
        conversacionId,
        uid
      );

      await ChatService.eliminarSiEstaVacia(
        conversacionId
      );

      return res.status(200).json({
        ok: true,
        mensaje: "Conversación verificada.",
      });

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // OBTENER PARTICIPANTES DE UN GRUPO
  // ==========================================

  static async obtenerParticipantes(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { conversacionId } = req.params;

      await ChatService.validarParticipante(
        conversacionId,
        uid
      );

      const participantes =
        await ChatService.obtenerParticipantes(
          conversacionId
        );

      return res.status(200).json(participantes);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // VACIAR CONVERSACIÓN
  // ==========================================

  static async vaciarConversacion(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { conversacionId } = req.params;

      await ChatService.validarParticipante(conversacionId, uid);

      const userId = req.body?.userId || req.query?.userId || uid;

      if (userId !== uid) {
        return res.status(403).json({ error: "No autorizado." });
      }

      const afectados = await ChatService.vaciarConversacion(conversacionId, uid);

      return res.status(200).json({
        ok: true,
        afectados,
        eliminados: afectados,
      });

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // ELIMINAR MENSAJE
  // ==========================================

  static async eliminarMensaje(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { mensajeId } = req.params;
      const { userId, paraTodos = false } = req.body || {};

      if (userId && userId !== uid) {
        return res.status(403).json({
          error: "No autorizado.",
        });
      }

      if (typeof paraTodos !== "boolean") {
        return res.status(400).json({
          error: "El campo paraTodos debe ser booleano.",
        });
      }

      const resultado =
        await ChatService.eliminarMensaje(
          mensajeId,
          uid,
          paraTodos
        );

      return res.status(200).json(resultado);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // EDITAR GRUPO (con soporte para foto)
  // ==========================================

  static async editarGrupo(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) {
        if (req.file) fs.unlink(req.file.path, () => {});
        return;
      }

      const { conversacionId } = req.params;
      const { nombre } = req.body;
      const nombreArchivoFoto = req.file ? req.file.filename : null;

      const grupo = await ChatService.editarGrupo(
        conversacionId,
        { nombre, nombreArchivoFoto },
        uid
      );

      return res.status(200).json(grupo);

    } catch (error) {
      if (req.file) fs.unlink(req.file.path, () => {});
      return responderError(res, error);
    }
  }

  // ==========================================
  // AGREGAR PARTICIPANTE AL GRUPO
  // ==========================================

  static async agregarParticipante(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { conversacionId } = req.params;
      const { uid: nuevoUid } = req.body;

      if (!nuevoUid) {
        return res.status(400).json({
          error: "Se requiere uid.",
        });
      }

      const grupo = await ChatService.agregarParticipanteGrupo(
        conversacionId,
        nuevoUid,
        uid
      );

      return res.status(200).json(grupo);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // ELIMINAR PARTICIPANTE DEL GRUPO
  // ==========================================

  static async eliminarParticipante(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { conversacionId, uid: uidAEliminar } = req.params;

      const grupo = await ChatService.eliminarParticipanteGrupo(
        conversacionId,
        uidAEliminar,
        uid
      );

      return res.status(200).json(grupo);

    } catch (error) {
      return responderError(res, error);
    }
  }
}

module.exports = ChatController;