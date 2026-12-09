const express = require("express");
const router = express.Router();
const LlamadaController = require("../controllers/LlamadaController");
const { verificarToken } = require("../middleware/authMiddleware");

router.post("/notificar", verificarToken, LlamadaController.notificar);

module.exports = router;
