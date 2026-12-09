const express = require("express");
const router = express.Router();

const ChatController = require("../controllers/ChatController");
const upload = require("../config/multer");
const uploadGrupo = require("../config/multerGrupo");
const { verificarToken } = require("../middleware/authMiddleware");

router.use(verificarToken);
router.post("/mensaje",ChatController.enviarMensaje);
router.get("/mensajes/:conversacionId",ChatController.obtenerMensajes);
router.post("/conversacion",ChatController.obtenerOCrearConversacion);
router.get("/conversaciones/:uid",ChatController.obtenerConversaciones);
router.patch("/mensajes/:conversacionId/leer",ChatController.marcarComoLeidos);
router.get("/no-leidos",ChatController.obtenerTotalNoLeidos);
router.post("/mensaje-audio",upload.single("audio"),ChatController.enviarMensajeAudio);
router.post("/mensaje/:mensajeId/transcribir",ChatController.transcribirMensajeAudio);
router.post("/grupo",uploadGrupo.single("foto"),ChatController.crearGrupo);
router.patch("/grupo/:conversacionId",uploadGrupo.single("foto"),ChatController.editarGrupo);
router.get("/participantes/:conversacionId",ChatController.obtenerParticipantes);
router.post("/grupo/:conversacionId/participante", ChatController.agregarParticipante);
router.delete("/grupo/:conversacionId/participante/:uid",ChatController.eliminarParticipante);
router.delete("/conversacion/:conversacionId/vacia",ChatController.eliminarSiEstaVacia);
router.delete("/conversacion/:conversacionId/mensajes",ChatController.vaciarConversacion);
router.delete("/mensaje/:mensajeId",ChatController.eliminarMensaje);

module.exports = router;