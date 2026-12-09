
const UsuarioService = require("../services/UsuarioService");
const UsuarioRepository = require("../repositories/UsuarioRepository");

const {
  esErrorCredenciales,
  MENSAJE_CREDENCIALES,
} = require("../config/firebaseCheck");

function responderError(res, error, statusPorDefecto) {
  if (esErrorCredenciales(error)) {
    console.error(
      "Firebase rechazó las credenciales:",
      error.message
    );

    return res.status(503).json({
      error: MENSAJE_CREDENCIALES,
    });
  }

  return res.status(statusPorDefecto).json({
    error: error.message,
  });
}

// Evitar devolver información privada del usuario.
function limpiarUsuario(usuario) {
  const {
    contraseña,
    ref,
    resetToken,
    resetTokenExpira,
    fcmToken,
    ...usuarioSeguro
  } = usuario;

  return usuarioSeguro;
}

class UsuarioController {

  // REGISTRO
  static async registrar(req, res) {
    try {
      const usuario = await UsuarioService.registrar(req.body);

      res.status(201).json(limpiarUsuario(usuario));

    } catch (error) {
      responderError(res, error, 400);
    }
  }

  // INICIAR SESIÓN
  static async iniciarSesion(req, res) {
    try {
      const { usuario, token } =
        await UsuarioService.iniciarSesion(req.body);

      res.status(200).json({
        ...limpiarUsuario(usuario),
        token,
      });

    } catch (error) {
      responderError(res, error, 401);
    }
  }

  // COMPLETAR PERFIL
  static async completarPerfil(req, res) {
    try {
      const { id } = req.params;

      const usuario = await UsuarioService.completarPerfil(
        id,
        req.body
      );

      res.status(200).json(limpiarUsuario(usuario));

    } catch (error) {
      responderError(res, error, 400);
    }
  }

  // INICIAR SESIÓN CON GOOGLE
  static async loginConGoogle(req, res) {
    try {
      const { idToken } = req.body;

      if (!idToken) {
        throw new Error("Falta el token de Google.");
      }

      const { usuario, token } =
        await UsuarioService.loginConGoogle(idToken);

      res.status(200).json({
        ...limpiarUsuario(usuario),
        token,
      });

    } catch (error) {
      responderError(res, error, 401);
    }
  }

  // RECUPERAR CONTRASEÑA
  static async solicitarRecuperacion(req, res) {
    try {
      const { correo } = req.body;

      if (!correo) {
        throw new Error("El correo es obligatorio.");
      }

      const resultado =
        await UsuarioService.solicitarRecuperacion(correo);

      res.status(200).json(resultado);

    } catch (error) {
      responderError(res, error, 400);
    }
  }

  // RESTABLECER CONTRASEÑA
  static async restablecerContraseña(req, res) {
    try {
      const resultado =
        await UsuarioService.restablecerContraseña(req.body);

      res.status(200).json(resultado);

    } catch (error) {
      responderError(res, error, 400);
    }
  }

  // LISTAR USUARIOS
  static async listarUsuarios(req, res) {
    try {
      const { excluir } = req.query;

      const usuarios =
        await UsuarioService.listarUsuarios(excluir);

      res.status(200).json(
        usuarios.map(limpiarUsuario)
      );

    } catch (error) {
      responderError(res, error, 400);
    }
  }

  // ACTUALIZAR FOTO DE PERFIL
  static async actualizarFotoPerfil(req, res) {
    try {
      const { id } = req.params;

      if (!req.file) {
        return res.status(400).json({
          error: "No se recibió ninguna imagen",
        });
      }

      const usuario =
        await UsuarioService.actualizarFotoPerfil(
          id,
          req.file.filename
        );

      res.status(200).json(limpiarUsuario(usuario));

    } catch (error) {
      console.error("Error actualizando foto:", error);

      responderError(res, error, 400);
    }
  }

  // ACTUALIZAR DATOS PERSONALES
  static async actualizarDatosPersonales(req, res) {
    try {
      const { id } = req.params;

      const usuario =
        await UsuarioService.actualizarDatosPersonales(
          id,
          req.body
        );

      res.status(200).json(limpiarUsuario(usuario));

    } catch (error) {
      responderError(res, error, 400);
    }
  }

  // ACTUALIZAR INFORMACIÓN DEL PERFIL
  static async actualizarInfo(req, res) {
    try {
      const { id } = req.params;
      const { info } = req.body;

      const usuario =
        await UsuarioService.actualizarInfo(id, info);

      res.status(200).json(limpiarUsuario(usuario));

    } catch (error) {
      responderError(res, error, 400);
    }
  }

  // NOTIFICACIONES FIREBASE
  static async actualizarTokenFCM(req, res) {
    try {
      const { id } = req.params;
      const { fcmToken } = req.body;

      if (!fcmToken) {
        return res.status(400).json({
          error: "Falta el token FCM.",
        });
      }

      if (req.usuario?.uid !== id) {
        return res.status(403).json({
          error: "No autorizado.",
        });
      }

      await UsuarioRepository.guardarTokenFCM(
        id,
        fcmToken
      );

      res.status(200).json({
        ok: true,
      });

    } catch (error) {
      responderError(res, error, 400);
    }
  }

  // ACTUALIZAR ESTADO EN LÍNEA
  static async actualizarPresencia(req, res) {
    try {
      const { id } = req.params;
      const { enLinea } = req.body;

      // Solo el propietario puede cambiar su presencia.
      if (req.usuario?.uid !== id) {
        return res.status(403).json({
          error: "No autorizado.",
        });
      }

      if (typeof enLinea !== "boolean") {
        return res.status(400).json({
          error: "El estado enLinea debe ser booleano.",
        });
      }

      const presencia =
        await UsuarioRepository.actualizarPresencia(
          id,
          enLinea
        );

      res.status(200).json({
        ok: true,
        ...presencia,
      });

    } catch (error) {
      responderError(res, error, 400);
    }
  }

  // CONSULTAR ESTADO EN LÍNEA Y ÚLTIMA CONEXIÓN
  static async obtenerPresencia(req, res) {
    try {
      const { id } = req.params;

      if (!req.usuario?.uid) {
        return res.status(401).json({
          error: "Debes iniciar sesión.",
        });
      }

      const presencia =
        await UsuarioRepository.obtenerPresencia(id);

      res.status(200).json(presencia);

    } catch (error) {
      responderError(res, error, 400);
    }
  }
}

module.exports = UsuarioController;
