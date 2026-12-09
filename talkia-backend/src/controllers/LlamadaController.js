const ConversacionRepository = require("../repositories/ConversacionRepository");
const UsuarioRepository = require("../repositories/UsuarioRepository");
const PushNotificationService = require("../services/PushNotificationService");

class LlamadaController {
  static async notificar(req, res) {
    try {
      const { conversacionId } = req.body;
      const remitenteId = req.usuario?.uid;
      if (!conversacionId || !remitenteId) return res.status(400).json({ error: "Datos incompletos." });
      const conversacion = await ConversacionRepository.obtenerPorId(conversacionId);
      if (!conversacion || !conversacion.participantes.includes(remitenteId)) {
        return res.status(404).json({ error: "Conversación no encontrada." });
      }
      const remitente = await UsuarioRepository.buscarPorId(remitenteId);
      const nombre = [remitente?.nombre, remitente?.apellido].filter(Boolean).join(" ") || "Talkia";
      const destinatarios = conversacion.participantes.filter(id => id !== remitenteId);
      await Promise.all(destinatarios.map(destinatarioId =>
        PushNotificationService.enviarLlamada({ destinatarioId, remitenteNombre: nombre, conversacionId })
      ));
      return res.status(200).json({ ok: true });
    } catch (error) {
      return res.status(400).json({ error: error.message });
    }
  }
}
module.exports = LlamadaController;
