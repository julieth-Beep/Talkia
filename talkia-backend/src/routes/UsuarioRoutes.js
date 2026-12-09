
const express = require("express");
const router = express.Router();

const UsuarioController = require("../controllers/UsuarioController");
const uploadFotos = require("../config/multerFotos");
const { verificarToken } = require("../middleware/authMiddleware");

// AUTENTICACIÓN
router.post("/registro", UsuarioController.registrar);
router.post("/login", UsuarioController.iniciarSesion);
router.post("/google", UsuarioController.loginConGoogle);

// RECUPERACIÓN DE CONTRASEÑA
router.post("/recuperar", UsuarioController.solicitarRecuperacion);
router.post("/restablecer", UsuarioController.restablecerContraseña);

// LISTAR USUARIOS
router.get("/", UsuarioController.listarUsuarios);

// PERFIL
router.patch("/:id/perfil", UsuarioController.completarPerfil);

router.patch(
  "/:id/foto",
  uploadFotos.single("foto"),
  UsuarioController.actualizarFotoPerfil
);

router.patch(
  "/:id/datos",
  UsuarioController.actualizarDatosPersonales
);

router.patch(
  "/:id/info",
  UsuarioController.actualizarInfo
);

// NOTIFICACIONES FIREBASE
router.patch(
  "/:id/fcm-token",
  verificarToken,
  UsuarioController.actualizarTokenFCM
);

// ACTUALIZAR ESTADO DE CONEXIÓN
router.patch(
  "/:id/presencia",
  verificarToken,
  UsuarioController.actualizarPresencia
);

// CONSULTAR ESTADO Y ÚLTIMA CONEXIÓN
router.get(
  "/:id/presencia",
  verificarToken,
  UsuarioController.obtenerPresencia
);

module.exports = router;
