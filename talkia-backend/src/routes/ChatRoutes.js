const express = require("express");
const router = express.Router();
const ChatController = require("../controllers/ChatController");
const upload = require("../config/multer");

router.post("/mensaje", ChatController.enviarMensaje);
router.get("/mensajes/:conversacionId", ChatController.obtenerMensajes);
router.post("/conversacion", ChatController.obtenerOCrearConversacion);
router.get("/conversaciones/:uid", ChatController.obtenerConversaciones);
router.patch("/mensajes/:conversacionId/leer", ChatController.marcarComoLeidos);
router.post("/mensaje-audio", upload.single("audio"), ChatController.enviarMensajeAudio);
router.post("/mensaje/:mensajeId/transcribir", ChatController.transcribirMensajeAudio);
router.post("/grupo", ChatController.crearGrupo); 
router.delete("/conversacion/:conversacionId/vacia", ChatController.eliminarSiEstaVacia);
router.get("/participantes/:conversacionId", ChatController.obtenerParticipantes);
router.delete("/conversacion/:conversacionId/mensajes", ChatController.vaciarConversacion);
router.delete("/mensaje/:mensajeId", ChatController.eliminarMensaje);

module.exports = router;