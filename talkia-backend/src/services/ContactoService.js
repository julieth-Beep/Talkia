
const Contacto = require("../models/Contacto");
const ContactoRepository = require("../repositories/ContactoRepository");
const UsuarioRepository = require("../repositories/UsuarioRepository");
const ConversacionRepository = require("../repositories/ConversacionRepository");

class ContactoService {

  // ==========================================
  // VALIDAR PROPIETARIO DEL CONTACTO
  // ==========================================

  static async validarPropietario(contactoId, duenoId) {
    const contacto =
      await ContactoRepository.buscarPorId(contactoId);

    if (!contacto) {
      throw new Error("Contacto no encontrado.");
    }

    if (!duenoId || contacto.duenoId !== duenoId) {
      throw new Error("Usuario no autorizado.");
    }

    return contacto;
  }

  // ==========================================
  // AGREGAR CONTACTO
  // ==========================================

  static async agregarContacto({
    duenoId,
    contactoId,
    nombrePersonalizado,
  }) {
    if (!duenoId || !contactoId) {
      throw new Error("Datos del contacto incompletos.");
    }

    if (duenoId === contactoId) {
      throw new Error(
        "No puedes agregarte a ti mismo como contacto."
      );
    }

    const usuario =
      await UsuarioRepository.buscarPorId(contactoId);

    if (!usuario) {
      throw new Error("El usuario no existe.");
    }

    if (
      typeof nombrePersonalizado !== "string" ||
      !nombrePersonalizado.trim()
    ) {
      throw new Error(
        "Debes asignar un nombre personalizado."
      );
    }

    const nuevoContacto = new Contacto({
      duenoId,
      contactoId,
      nombrePersonalizado: nombrePersonalizado.trim(),
    });

    return ContactoRepository.guardar(nuevoContacto);
  }

  // ==========================================
  // CALCULAR ESTADO DE CONEXIÓN
  // ==========================================

  static obtenerPresencia(usuario) {
    const ultimaConexion =
      usuario?.ultimaConexion || null;

    const ultimaActividad = ultimaConexion
      ? new Date(ultimaConexion).getTime()
      : 0;

    const diferencia =
      Date.now() - ultimaActividad;

    const enLinea =
      usuario?.enLinea === true &&
      diferencia >= 0 &&
      diferencia < 90000;

    return {
      enLinea,
      ultimaConexion,
    };
  }

  // ==========================================
  // INFORMACIÓN PÚBLICA DEL USUARIO
  // ==========================================

  static datosPublicos(usuario) {
    if (!usuario) return null;

    return {
      id: usuario.id,
      nombre: usuario.nombre || "",
      apellido: usuario.apellido || "",
      username: usuario.username || "",
      foto_url: usuario.foto_url || "",
      idiomaPredeterminado:
        usuario.idiomaPredeterminado || "Español",

      ...this.obtenerPresencia(usuario),
    };
  }

  // ==========================================
  // LISTAR CONTACTOS
  // ==========================================

  static async listarContactos(duenoId) {
    const contactos =
      await ContactoRepository.obtenerContactosDeUsuario(
        duenoId
      );

    const contactosEnriquecidos = await Promise.all(
      contactos.map(async contacto => {

        const usuario =
          await UsuarioRepository.buscarPorId(
            contacto.contactoId
          );

        const favorito =
          (contacto.esFavorito ??
            contacto.favorito) === true;

        return {
          id: contacto.id,

          contactoId: contacto.contactoId,

          nombrePersonalizado:
            contacto.nombrePersonalizado,

          favorito,

          esFavorito: favorito,

          fechaAgregado:
            contacto.fechaAgregado ||
            contacto.fechaCreacion ||
            null,

          usuario: this.datosPublicos(usuario),
        };
      })
    );

    // Favoritos primero, después alfabéticamente.
    contactosEnriquecidos.sort((a, b) => {
      if (a.favorito !== b.favorito) {
        return Number(b.favorito) -
          Number(a.favorito);
      }

      return (a.nombrePersonalizado || "")
        .localeCompare(
          b.nombrePersonalizado || "",
          "es",
          { sensitivity: "base" }
        );
    });

    return contactosEnriquecidos;
  }

  // ==========================================
  // LISTAR CONTACTOS FAVORITOS
  // ==========================================

  static async listarFavoritos(duenoId) {
    const contactos =
      await this.listarContactos(duenoId);

    return contactos.filter(
      contacto => contacto.esFavorito
    );
  }

  // ==========================================
  // BUSCAR USUARIOS PARA AGREGAR
  // ==========================================

  static async buscarUsuarioParaAgregar(
    duenoId,
    query
  ) {
    const q = String(query || "")
      .toLowerCase()
      .trim();

    if (!q) return [];

    const usuarios =
      await UsuarioRepository.listarTodos();

    return usuarios
      .filter(u => u.id !== duenoId)

      .filter(u => {
        const username =
          (u.username || "").toLowerCase();

        const nombre =
          `${u.nombre || ""} ${u.apellido || ""}`
            .toLowerCase();

        return username.includes(q) ||
          nombre.includes(q);
      })

      .slice(0, 20)

      .map(u => ({
        id: u.id,
        nombre: u.nombre,
        apellido: u.apellido || "",
        username: u.username || "",
        foto_url: u.foto_url || "",
      }));
  }

  // ==========================================
  // BUSCAR EN MIS CONTACTOS
  // ==========================================

  static async buscarEnMisContactos(
    duenoId,
    query
  ) {
    const contactos =
      await this.listarContactos(duenoId);

    const q = String(query || "")
      .toLowerCase()
      .trim();

    if (!q) return contactos;

    return contactos.filter(c => {
      const nombrePersonalizado =
        (c.nombrePersonalizado || "")
          .toLowerCase();

      const username =
        (c.usuario?.username || "")
          .toLowerCase();

      const nombreReal =
        `${c.usuario?.nombre || ""} ${c.usuario?.apellido || ""}`
          .toLowerCase();

      return nombrePersonalizado.includes(q) ||
        username.includes(q) ||
        nombreReal.includes(q);
    });
  }

  // ==========================================
  // ACTUALIZAR CONTACTO
  // ==========================================

  static async actualizarContacto(
    contactoId,
    cambios,
    duenoId
  ) {
    await this.validarPropietario(
      contactoId,
      duenoId
    );

    if (!cambios || typeof cambios !== "object") {
      throw new Error("Cambios inválidos.");
    }

    const favorito =
      cambios.esFavorito ?? cambios.favorito;

    const tieneNombre =
      cambios.nombrePersonalizado !== undefined;

    const tieneFavorito =
      favorito !== undefined;

    if (!tieneNombre && !tieneFavorito) {
      throw new Error("No se recibieron cambios.");
    }

    // Validar antes de realizar modificaciones.
    if (
      tieneNombre &&
      (
        typeof cambios.nombrePersonalizado !== "string" ||
        !cambios.nombrePersonalizado.trim()
      )
    ) {
      throw new Error(
        "El nombre personalizado no puede estar vacío."
      );
    }

    if (
      tieneFavorito &&
      typeof favorito !== "boolean"
    ) {
      throw new Error(
        "El estado de favorito debe ser booleano."
      );
    }

    let actualizado;

    if (tieneNombre) {
      actualizado =
        await ContactoRepository.actualizarNombre(
          contactoId,
          cambios.nombrePersonalizado.trim()
        );
    }

    if (tieneFavorito) {
      actualizado =
        await ContactoRepository.toggleFavorito(
          contactoId,
          favorito,
          duenoId
        );
    }

    return {
      ...actualizado,
      mensaje: "Contacto actualizado.",
    };
  }

  // ==========================================
  // AGREGAR O QUITAR FAVORITO POR DOCUMENTO
  // ==========================================

  static async actualizarFavorito({
    contactoId,
    duenoId,
    favorito,
  }) {
    await this.validarPropietario(
      contactoId,
      duenoId
    );

    if (typeof favorito !== "boolean") {
      throw new Error(
        "El estado de favorito debe ser booleano."
      );
    }

    const contacto =
      await ContactoRepository.toggleFavorito(
        contactoId,
        favorito,
        duenoId
      );

    return {
      ...contacto,
      ok: true,
      favorito,
      esFavorito: favorito,

      mensaje: favorito
        ? "Contacto agregado a favoritos."
        : "Contacto eliminado de favoritos.",
    };
  }

  // ==========================================
  // FAVORITOS DESDE LA LISTA DE CHATS
  // ==========================================

  static async actualizarFavoritoPorUsuario({
    duenoId,
    contactoId,
    favorito,
  }) {
    if (!duenoId || !contactoId) {
      throw new Error("Datos incompletos.");
    }

    if (typeof favorito !== "boolean") {
      throw new Error(
        "El estado de favorito debe ser booleano."
      );
    }

    const contacto =
      await ContactoRepository.actualizarFavoritoPorUsuario(
        duenoId,
        contactoId,
        favorito
      );

    return {
      ...contacto,
      ok: true,
      favorito,
      esFavorito: favorito,

      mensaje: favorito
        ? "Contacto agregado a favoritos."
        : "Contacto eliminado de favoritos.",
    };
  }

  // ==========================================
  // ELIMINAR CONTACTO
  // ==========================================

  static async eliminarContacto(
    contactoId,
    duenoId
  ) {
    await this.validarPropietario(
      contactoId,
      duenoId
    );

    await ContactoRepository.eliminar(
      contactoId
    );

    return {
      ok: true,
      mensaje: "Contacto eliminado.",
    };
  }

  // ==========================================
  // PERSONAS DISPONIBLES PARA CHATS Y GRUPOS
  // ==========================================

  static async obtenerPersonasDisponibles(
    duenoId
  ) {
    const contactos =
      await this.listarContactos(duenoId);

    const idsContactos = new Set(
      contactos
        .map(c => c.usuario?.id)
        .filter(Boolean)
    );

    const conversaciones =
      await ConversacionRepository.obtenerConversacionesDeUsuario(
        duenoId
      );

    const idsDeConversaciones = new Set();

    conversaciones.forEach(conv => {
      (conv.participantes || []).forEach(uid => {
        if (uid !== duenoId) {
          idsDeConversaciones.add(uid);
        }
      });
    });

    const idsUnicos = new Set([
      ...idsContactos,
      ...idsDeConversaciones,
    ]);

    idsUnicos.delete(duenoId);

    const usuarios = await Promise.all(
      [...idsUnicos].map(uid =>
        UsuarioRepository.buscarPorId(uid)
      )
    );

    const contactosMap = new Map();

    contactos.forEach(c => {
      if (c.usuario?.id) {
        contactosMap.set(c.usuario.id, c);
      }
    });

    return usuarios
      .filter(u => u != null)

      .map(u => {
        const contacto =
          contactosMap.get(u.id);

        const favorito =
          contacto?.esFavorito === true;

        return {
          ...this.datosPublicos(u),

          nombrePersonalizado:
            contacto?.nombrePersonalizado || null,

          esContacto: !!contacto,

          favorito,

          esFavorito: favorito,
        };
      })

      .sort((a, b) => {
        // Favoritos primero.
        if (a.esFavorito !== b.esFavorito) {
          return Number(b.esFavorito) -
            Number(a.esFavorito);
        }

        // Después los contactos guardados.
        if (a.esContacto !== b.esContacto) {
          return Number(b.esContacto) -
            Number(a.esContacto);
        }

        const nombreA =
          a.nombrePersonalizado ||
          a.nombre ||
          "";

        const nombreB =
          b.nombrePersonalizado ||
          b.nombre ||
          "";

        return nombreA.localeCompare(
          nombreB,
          "es",
          { sensitivity: "base" }
        );
      });
  }

  // ==========================================
  // OBTENER NOMBRE Y DATOS DEL CONTACTO
  // ==========================================

  static async obtenerNombreAMostrar(
    duenoId,
    contactoId
  ) {
    const contacto =
      await ContactoRepository.buscarPorDuenoYContacto(
        duenoId,
        contactoId
      );

    const usuario =
      await UsuarioRepository.buscarPorId(
        contactoId
      );

    if (!usuario) return null;

    const nombreReal = [
      usuario.nombre,
      usuario.apellido,
    ].filter(Boolean).join(" ");

    const username =
      String(usuario.username || "").trim();

    const usernameValido =
      username !== "" &&
      username.toLowerCase() !== "undefined";

    const nombreAMostrar =
      contacto?.nombrePersonalizado ||
      (
        usernameValido
          ? `@${username}`
          : nombreReal || "Usuario"
      );

    const favorito =
      (contacto?.esFavorito ??
        contacto?.favorito) === true;

    return {
      id: usuario.id,

      contactoDocumentoId:
        contacto?.id || null,

      nombreAMostrar,

      esContacto: !!contacto,

      username,

      nombreReal,

      foto_url: usuario.foto_url || "",

      favorito,

      esFavorito: favorito,

      ...this.obtenerPresencia(usuario),
    };
  }
}

module.exports = ContactoService;
