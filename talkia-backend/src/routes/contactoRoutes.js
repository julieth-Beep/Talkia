
const express = require("express");
const router = express.Router();

const ContactoController = require("../controllers/ContactoController");
const { verificarToken } = require("../middleware/authMiddleware");

// ==========================================
// AUTENTICACIÓN OBLIGATORIA
// ==========================================

router.use(verificarToken);

// ==========================================
// AGREGAR CONTACTO
// ==========================================

router.post(
  "/",
  ContactoController.agregar
);

// ==========================================
// PERSONAS DISPONIBLES
// ==========================================

router.get(
  "/personas-disponibles/:duenoId",
  ContactoController.personasDisponibles
);

// ==========================================
// BUSCAR USUARIOS
// ==========================================

router.get(
  "/buscar-usuario/:duenoId",
  ContactoController.buscarUsuario
);

// ==========================================
// BUSCAR EN MIS CONTACTOS
// ==========================================

router.get(
  "/mis-contactos/:duenoId",
  ContactoController.buscarEnMisContactos
);

// ==========================================
// NOMBRE Y DATOS DEL CONTACTO
// ==========================================

router.get(
  "/nombre-amostrar/:duenoId/:contactoId",
  ContactoController.obtenerNombreAMostrar
);

// ==========================================
// LISTAR FAVORITOS
// ==========================================

router.get(
  "/favoritos/:duenoId",
  ContactoController.listarFavoritos
);

// ==========================================
// FAVORITOS DESDE LAS CONVERSACIONES
// ==========================================

router.patch(
  "/favorito-usuario/:contactoId",
  ContactoController.actualizarFavoritoPorUsuario
);

// ==========================================
// FAVORITOS DESDE MIS CONTACTOS
// ==========================================

router.patch(
  "/:contactoId/favorito",
  ContactoController.actualizarFavorito
);

// ==========================================
// LISTAR CONTACTOS
// ==========================================

router.get(
  "/:duenoId",
  ContactoController.listar
);

// ==========================================
// ACTUALIZAR CONTACTO
// ==========================================

router.patch(
  "/:contactoId",
  ContactoController.actualizar
);

// ==========================================
// ELIMINAR CONTACTO
// ==========================================

router.delete(
  "/:contactoId",
  ContactoController.eliminar
);

module.exports = router;
