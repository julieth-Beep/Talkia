
const ContactoService = require("../services/ContactoService");

// MANEJO DE ERRORES
function responderError(res, error) {
  const mensaje = error.message || "Error interno.";

  console.error("Error en ContactoController:", mensaje);

  if (
    mensaje.includes("no autorizado") ||
    mensaje.includes("No autorizado")
  ) {
    return res.status(403).json({
      error: mensaje,
    });
  }

  if (
    mensaje.includes("no encontrado") ||
    mensaje.includes("no encontrada") ||
    mensaje.includes("no existe")
  ) {
    return res.status(404).json({
      error: mensaje,
    });
  }

  if (
    mensaje.includes("RESOURCE_EXHAUSTED") ||
    mensaje.includes("Quota exceeded")
  ) {
    return res.status(503).json({
      error: "Límite de uso de Firebase alcanzado.",
    });
  }

  return res.status(400).json({
    error: mensaje,
  });
}

// VALIDAR USUARIO AUTENTICADO
function obtenerUsuarioAutenticado(req, res) {
  const uid = req.usuario?.uid;

  if (!uid) {
    res.status(401).json({
      error: "Debes iniciar sesión.",
    });

    return null;
  }

  return uid;
}

// VALIDAR PROPIETARIO
function validarDueno(req, res) {
  const uid = obtenerUsuarioAutenticado(req, res);

  if (!uid) return null;

  const duenoId = req.params.duenoId;

  if (duenoId && duenoId !== uid) {
    res.status(403).json({
      error: "Usuario no autorizado.",
    });

    return null;
  }

  return uid;
}

class ContactoController {

  // ==========================================
  // AGREGAR CONTACTO
  // ==========================================

  static async agregar(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const {
        duenoId,
        contactoId,
        nombrePersonalizado,
      } = req.body;

      if (duenoId && duenoId !== uid) {
        return res.status(403).json({
          error: "Usuario no autorizado.",
        });
      }

      const contacto =
        await ContactoService.agregarContacto({
          duenoId: uid,
          contactoId,
          nombrePersonalizado,
        });

      return res.status(201).json(contacto);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // LISTAR CONTACTOS
  // ==========================================

  static async listar(req, res) {
    try {
      const uid = validarDueno(req, res);

      if (!uid) return;

      const contactos =
        await ContactoService.listarContactos(uid);

      return res.status(200).json(contactos);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // LISTAR FAVORITOS
  // ==========================================

  static async listarFavoritos(req, res) {
    try {
      const uid = validarDueno(req, res);

      if (!uid) return;

      const favoritos =
        await ContactoService.listarFavoritos(uid);

      return res.status(200).json(favoritos);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // BUSCAR USUARIOS
  // ==========================================

  static async buscarUsuario(req, res) {
    try {
      const uid = validarDueno(req, res);

      if (!uid) return;

      const { q } = req.query;

      const usuarios =
        await ContactoService.buscarUsuarioParaAgregar(
          uid,
          q || ""
        );

      return res.status(200).json(usuarios);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // BUSCAR EN MIS CONTACTOS
  // ==========================================

  static async buscarEnMisContactos(req, res) {
    try {
      const uid = validarDueno(req, res);

      if (!uid) return;

      const { q } = req.query;

      const contactos =
        await ContactoService.buscarEnMisContactos(
          uid,
          q || ""
        );

      return res.status(200).json(contactos);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // ACTUALIZAR CONTACTO
  // ==========================================

  static async actualizar(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { contactoId } = req.params;

      const resultado =
        await ContactoService.actualizarContacto(
          contactoId,
          req.body,
          uid
        );

      return res.status(200).json(resultado);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // AGREGAR O QUITAR FAVORITO
  // MEDIANTE ID DEL DOCUMENTO
  // ==========================================

  static async actualizarFavorito(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { contactoId } = req.params;

      const { favorito, esFavorito } = req.body || {};

      const estado = esFavorito ?? favorito;

      if (typeof estado !== "boolean") {
        return res.status(400).json({
          error: "El estado de favorito debe ser booleano.",
        });
      }

      const resultado =
        await ContactoService.actualizarFavorito({
          contactoId,
          duenoId: uid,
          favorito: estado,
        });

      return res.status(200).json(resultado);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // FAVORITO DESDE LA LISTA DE CONVERSACIONES
  // MEDIANTE ID DEL USUARIO
  // ==========================================

  static async actualizarFavoritoPorUsuario(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { contactoId } = req.params;

      const { favorito, esFavorito } = req.body || {};

      const estado = esFavorito ?? favorito;

      if (typeof estado !== "boolean") {
        return res.status(400).json({
          error: "El estado de favorito debe ser booleano.",
        });
      }

      const resultado =
        await ContactoService.actualizarFavoritoPorUsuario({
          duenoId: uid,
          contactoId,
          favorito: estado,
        });

      return res.status(200).json(resultado);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // ELIMINAR CONTACTO
  // ==========================================

  static async eliminar(req, res) {
    try {
      const uid = obtenerUsuarioAutenticado(req, res);

      if (!uid) return;

      const { contactoId } = req.params;

      const resultado =
        await ContactoService.eliminarContacto(
          contactoId,
          uid
        );

      return res.status(200).json(resultado);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // PERSONAS DISPONIBLES PARA CHAT Y GRUPOS
  // ==========================================

  static async personasDisponibles(req, res) {
    try {
      const uid = validarDueno(req, res);

      if (!uid) return;

      const personas =
        await ContactoService.obtenerPersonasDisponibles(
          uid
        );

      return res.status(200).json(personas);

    } catch (error) {
      return responderError(res, error);
    }
  }

  // ==========================================
  // OBTENER NOMBRE Y DATOS DEL CONTACTO
  // ==========================================

  static async obtenerNombreAMostrar(req, res) {
    try {
      const uid = validarDueno(req, res);

      if (!uid) return;

      const { contactoId } = req.params;

      const resultado =
        await ContactoService.obtenerNombreAMostrar(
          uid,
          contactoId
        );

      if (!resultado) {
        return res.status(404).json({
          error: "Usuario no encontrado.",
        });
      }

      return res.status(200).json(resultado);

    } catch (error) {
      return responderError(res, error);
    }
  }
}

module.exports = ContactoController;
