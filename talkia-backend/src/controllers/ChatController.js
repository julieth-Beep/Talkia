const ChatService = require("../services/ChatService");
const fs = require("fs");

class ChatController {
  //  Enviar mensaje
  static async enviarMensaje(req, res) {
    try {
      const { conversacionId, remitenteId, texto } = req.body;

      if (!conversacionId || !remitenteId || !texto) {
        return res.status(400).json({ error: "Faltan datos requeridos" });
      }

      const mensaje = await ChatService.enviarMensaje({
        conversacionId,
        remitenteId,
        texto
      });

      res.status(201).json(mensaje);
    } catch (error) {
      console.error("Error enviando mensaje:", error);
      res.status(400).json({ error: error.message });
    }
  }

  //  Obtener mensajes de una conversación
  static async obtenerMensajes(req, res) {
    try {
      const { conversacionId } = req.params;
      const { limit } = req.query;
      const userId = req.query.userId || null;

      const mensajes = await ChatService.obtenerMensajes(
        conversacionId,
        limit ? parseInt(limit) : 50,
        userId
      );

      res.status(200).json(mensajes);
    } catch (error) {
      console.error("Error obteniendo mensajes:", error);
      res.status(400).json({ error: error.message });
    }
  }

  //  Obtener o crear conversación
  static async obtenerOCrearConversacion(req, res) {
    try {
      const { uid1, uid2 } = req.body;

      if (!uid1 || !uid2) {
        return res.status(400).json({ error: "Se requieren dos IDs de usuario" });
      }

      const conversacion = await ChatService.obtenerOCrearConversacion(uid1, uid2);
      res.status(200).json(conversacion);
    } catch (error) {
      console.error("Error creando conversación:", error);
      res.status(400).json({ error: error.message });
    }
  }

  //  Obtener conversaciones del usuario
  static async obtenerConversaciones(req, res) {
    try {
      const { uid } = req.params;
      const conversaciones = await ChatService.obtenerConversaciones(uid);
      res.status(200).json(conversaciones);
    } catch (error) {
      console.error("Error obteniendo conversaciones:", error);
      res.status(400).json({ error: error.message });
    }
  }

  //  Marcar mensajes como leídos
  static async marcarComoLeidos(req, res) {
    try {
      const { conversacionId } = req.params;
      const { userId } = req.body;

      if (!userId) {
        return res.status(400).json({ error: "Se requiere userId" });
      }

      await ChatService.marcarComoLeidos(conversacionId, userId);
      res.status(200).json({ message: "Mensajes marcados como leídos" });
    } catch (error) {
      console.error("Error marcando mensajes como leídos:", error);
      res.status(400).json({ error: error.message });
    }
  }

  static async enviarMensajeAudio(req, res) {
    try {
      const { conversacionId, remitenteId } = req.body;

      if (!conversacionId || !remitenteId || !req.file) {
        return res.status(400).json({ error: "Faltan datos o el archivo de audio" });
      }

      const mensaje = await ChatService.enviarMensajeAudio({
        conversacionId,
        remitenteId,
        nombreArchivo: req.file.filename,
      });

      res.status(201).json(mensaje);
    } catch (error) {
      console.error("Error enviando audio:", error);
      res.status(400).json({ error: error.message });
    }
  }

  static async transcribirMensajeAudio(req, res) {
    try {
      const { mensajeId } = req.params;
      const { userId } = req.body;

      if (!mensajeId || !userId) {
        return res.status(400).json({ error: "Se requiere mensajeId y userId" });
      }

      const mensajeActualizado = await ChatService.transcribirMensajeAudio({
        mensajeId,
        userId,
      });

      res.status(200).json(mensajeActualizado);
    } catch (error) {
      console.error("Error transcribiendo audio:", error);
      res.status(400).json({ error: error.message });
    }
  }

  // ─── Crear grupo ────────────────────────────────────────
    // ─── Crear grupo (con foto opcional) ────────────────────
  static async crearGrupo(req, res) {
    try {
      const { nombre, creadorId } = req.body;
      let participantes = req.body.participantes;

      // En multipart los participantes llegan como string JSON
      if (typeof participantes === "string") {
        try {
          participantes = JSON.parse(participantes);
        } catch (_) {
          participantes = [];
        }
      }

      if (!creadorId) {
        if (req.file) fs.unlink(req.file.path, () => {});
        return res.status(400).json({ error: "Se requiere creadorId" });
      }

      const nombreArchivoFoto = req.file ? req.file.filename : null;

      const grupo = await ChatService.crearGrupo({
        nombre,
        creadorId,
        participantes,
        nombreArchivoFoto,
      });
      res.status(201).json(grupo);
    } catch (error) {
      // Si falló la validación, no dejamos la foto huérfana en disco
      if (req.file) fs.unlink(req.file.path, () => {});
      console.error("Error creando grupo:", error);
      res.status(400).json({ error: error.message });
    }
  }

  static async eliminarSiEstaVacia(req, res) {
    try {
      const { conversacionId } = req.params;
      await ChatService.eliminarSiEstaVacia(conversacionId);
      res.status(200).json({ mensaje: "Verificado" });
    } catch (error) {
      res.status(400).json({ error: error.message });
    }
  }

  static async obtenerParticipantes(req, res) {
    try {
      const { conversacionId } = req.params;
      const participantes = await ChatService.obtenerParticipantes(conversacionId);
      res.status(200).json(participantes);
    } catch (error) {
      console.error("Error obteniendo participantes:", error);
      res.status(400).json({ error: error.message });
    }
  }

  // Vaciar chat: solo para el usuario si viene userId
  static async vaciarConversacion(req, res) {
    try {
      const { conversacionId } = req.params;
      const userId = req.body?.userId || req.query?.userId || null;

      const afectados = await ChatService.vaciarConversacion(conversacionId, userId);
      res.status(200).json({ ok: true, afectados });
    } catch (error) {
      console.error("Error vaciando conversación:", error);
      res.status(400).json({ error: error.message });
    }
  }

  static async eliminarMensaje(req, res) {
  try {
    const { mensajeId } = req.params;
    const { userId, paraTodos } = req.body;

    if (!mensajeId) {
      return res.status(400).json({ error: "Se requiere mensajeId" });
    }

    if (paraTodos) {
      await ChatService.eliminarMensaje(mensajeId);
    } else {
      if (!userId) {
        return res.status(400).json({ error: "Se requiere userId para eliminar solo para mí" });
      }
      await ChatService.ocultarMensajeParaUsuario(mensajeId, userId);
    }

    res.status(200).json({ ok: true });
  } catch (error) {
    console.error("Error eliminando mensaje:", error);
    res.status(400).json({ error: error.message });
  }
}

  static async editarGrupo(req, res) {
  try {
    const { conversacionId } = req.params;
    const { nombre } = req.body;
    const nombreArchivoFoto = req.file ? req.file.filename : null;

    const grupo = await ChatService.editarGrupo(conversacionId, { nombre, nombreArchivoFoto });
    res.status(200).json(grupo);
  } catch (error) {
    console.error("Error editando grupo:", error);
    res.status(400).json({ error: error.message });
  }
}

static async agregarParticipante(req, res) {
  try {
    const { conversacionId } = req.params;
    const { uid } = req.body;

    if (!uid) return res.status(400).json({ error: "Se requiere uid" });

    const grupo = await ChatService.agregarParticipanteGrupo(conversacionId, uid);
    res.status(200).json(grupo);
  } catch (error) {
    console.error("Error agregando participante:", error);
    res.status(400).json({ error: error.message });
  }
}

static async eliminarParticipante(req, res) {
  try {
    const { conversacionId, uid } = req.params;

    const grupo = await ChatService.eliminarParticipanteGrupo(conversacionId, uid);
    res.status(200).json(grupo);
  } catch (error) {
    console.error("Error eliminando participante:", error);
    res.status(400).json({ error: error.message });
  }
}
}

module.exports = ChatController;