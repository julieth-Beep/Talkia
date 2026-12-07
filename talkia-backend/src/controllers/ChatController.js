const ChatService = require("../services/ChatService");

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
  static async crearGrupo(req, res) {
    try {
      const { nombre, creadorId, participantes } = req.body;

      if (!creadorId) {
        return res.status(400).json({ error: "Se requiere creadorId" });
      }

      const grupo = await ChatService.crearGrupo({ nombre, creadorId, participantes });
      res.status(201).json(grupo);
    } catch (error) {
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

      if (paraTodos) {
        await ChatService.eliminarMensaje(mensajeId);
      } else {
        await ChatService.ocultarMensajeParaUsuario(mensajeId, userId);
      }

      res.status(200).json({ ok: true });
    } catch (error) {
      console.error("Error eliminando mensaje:", error);
      res.status(400).json({ error: error.message });
    }
  }
}

module.exports = ChatController;