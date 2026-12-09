
const express = require("express");
const router = express.Router();

const ChatController = require("../controllers/ChatController");
const upload = require("../config/multer");
const { verificarToken } = require("../middleware/authMiddleware");

// ==========================================
// AUTENTICACIÓN OBLIGATORIA
// ==========================================

// Todas las rutas del chat requieren una sesión válida.
router.use(verificarToken);

// ==========================================
// MENSAJES DE TEXTO
// ==========================================

router.post(
  "/mensaje",
  ChatController.enviarMensaje
);

router.get(
  "/mensajes/:conversacionId",
  ChatController.obtenerMensajes
);

// ==========================================
// CONVERSACIONES
// ==========================================

router.post(
  "/conversacion",
  ChatController.obtenerOCrearConversacion
);

router.get(
  "/conversaciones/:uid",
  ChatController.obtenerConversaciones
);

// ==========================================
// MENSAJES LEÍDOS Y NO LEÍDOS
// ==========================================

router.patch(
  "/mensajes/:conversacionId/leer",
  ChatController.marcarComoLeidos
);

router.get(
  "/no-leidos",
  ChatController.obtenerTotalNoLeidos
);

// ==========================================
// MENSAJES DE AUDIO
// ==========================================

router.post(
  "/mensaje-audio",
  upload.single("audio"),
  ChatController.enviarMensajeAudio
);

// ==========================================
// TRANSCRIPCIÓN Y TRADUCCIÓN DE AUDIO
// ==========================================

router.post(
  "/mensaje/:mensajeId/transcribir",
  ChatController.transcribirMensajeAudio
);

// ==========================================
// GRUPOS
// ==========================================

router.post(
  "/grupo",
  ChatController.crearGrupo
);

router.get(
  "/participantes/:conversacionId",
  ChatController.obtenerParticipantes
);

// ==========================================
// ELIMINAR CONVERSACIONES VACÍAS
// ==========================================

router.delete(
  "/conversacion/:conversacionId/vacia",
  ChatController.eliminarSiEstaVacia
);

// ==========================================
// VACIAR CONVERSACIÓN
// ==========================================

router.delete(
  "/conversacion/:conversacionId/mensajes",
  ChatController.vaciarConversacion
);

// ==========================================
// ELIMINAR MENSAJES
// ==========================================

router.delete(
  "/mensaje/:mensajeId",
  ChatController.eliminarMensaje
);

module.exports = router;
