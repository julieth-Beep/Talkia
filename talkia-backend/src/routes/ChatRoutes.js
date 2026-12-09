const express = require("express");
const router = express.Router();
const ChatController = require("../controllers/ChatController");
const upload = require("../config/multer");
const uploadGrupo = require("../config/multerGrupo");

router.post("/mensaje", ChatController.enviarMensaje);
router.get("/mensajes/:conversacionId", ChatController.obtenerMensajes);
router.post("/conversacion", ChatController.obtenerOCrearConversacion);
router.get("/conversaciones/:uid", ChatController.obtenerConversaciones);
router.patch("/mensajes/:conversacionId/leer", ChatController.marcarComoLeidos);
router.post("/mensaje-audio", upload.single("audio"), ChatController.enviarMensajeAudio);
router.post("/mensaje/:mensajeId/transcribir", ChatController.transcribirMensajeAudio);
router.post("/grupo", uploadGrupo.single("foto"), ChatController.crearGrupo);
router.delete("/conversacion/:conversacionId/vacia", ChatController.eliminarSiEstaVacia);
router.get("/participantes/:conversacionId", ChatController.obtenerParticipantes);
router.delete("/conversacion/:conversacionId/mensajes", ChatController.vaciarConversacion);
router.delete("/mensaje/:mensajeId", ChatController.eliminarMensaje);
router.patch("/grupo/:conversacionId", uploadGrupo.single("foto"), ChatController.editarGrupo);
router.post("/grupo/:conversacionId/participante", ChatController.agregarParticipante);
router.delete("/grupo/:conversacionId/participante/:uid", ChatController.eliminarParticipante);

module.exports = router;