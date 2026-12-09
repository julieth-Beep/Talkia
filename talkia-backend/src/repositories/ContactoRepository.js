
const db = require("../config/firebase");

const coleccion = db.collection("contactos");

class ContactoRepository {

  // ==========================================
  // NORMALIZAR DATOS DEL CONTACTO
  // ==========================================

  static normalizarContacto(datos) {
    const esFavorito =
      datos.esFavorito ?? datos.favorito ?? false;

    return {
      ...datos,
      favorito: esFavorito === true,
      esFavorito: esFavorito === true,
    };
  }

  // ==========================================
  // GUARDAR NUEVO CONTACTO
  // ==========================================

  static async guardar(contacto) {
    if (!contacto.duenoId || !contacto.contactoId) {
      throw new Error("Datos del contacto incompletos.");
    }

    if (contacto.duenoId === contacto.contactoId) {
      throw new Error(
        "No puedes agregarte a tus propios contactos."
      );
    }

    const existente =
      await this.buscarPorDuenoYContacto(
        contacto.duenoId,
        contacto.contactoId
      );

    if (existente) {
      throw new Error(
        "Este usuario ya está en tus contactos."
      );
    }

    const nuevoContacto = {
      ...contacto,

      favorito: false,
      esFavorito: false,

      fechaCreacion: new Date().toISOString(),
      fechaActualizacion: new Date().toISOString(),
    };

    const docRef = await coleccion.add(
      nuevoContacto
    );

    return {
      id: docRef.id,
      ...nuevoContacto,
    };
  }

  // ==========================================
  // OBTENER CONTACTOS DEL USUARIO
  // ==========================================

  static async obtenerContactosDeUsuario(duenoId) {
    const snapshot = await coleccion
      .where("duenoId", "==", duenoId)
      .get();

    if (snapshot.empty) return [];

    const contactos = snapshot.docs.map(doc => ({
      ...this.normalizarContacto(doc.data()),
      id: doc.id,
    }));

    // Mostrar primero los contactos favoritos.
    contactos.sort((a, b) => {
      if (a.esFavorito !== b.esFavorito) {
        return Number(b.esFavorito) -
          Number(a.esFavorito);
      }

      return (a.nombrePersonalizado || "")
        .localeCompare(
          b.nombrePersonalizado || "",
          "es",
          { sensitivity: "base" }
        );
    });

    return contactos;
  }

  // ==========================================
  // BUSCAR CONTACTO POR PROPIETARIO Y USUARIO
  // ==========================================

  static async buscarPorDuenoYContacto(
    duenoId,
    contactoId
  ) {
    const snapshot = await coleccion
      .where("duenoId", "==", duenoId)
      .where("contactoId", "==", contactoId)
      .limit(1)
      .get();

    if (snapshot.empty) return null;

    const doc = snapshot.docs[0];

    return {
      ...this.normalizarContacto(doc.data()),
      id: doc.id,
      ref: doc.ref,
    };
  }

  // ==========================================
  // BUSCAR CONTACTO POR ID DEL DOCUMENTO
  // ==========================================

  static async buscarPorId(contactoId) {
    const doc = await coleccion
      .doc(contactoId)
      .get();

    if (!doc.exists) return null;

    return {
      ...this.normalizarContacto(doc.data()),
      id: doc.id,
    };
  }

  // ==========================================
  // ACTUALIZAR NOMBRE PERSONALIZADO
  // ==========================================

  static async actualizarNombre(
    contactoId,
    nuevoNombre
  ) {
    if (
      typeof nuevoNombre !== "string" ||
      !nuevoNombre.trim()
    ) {
      throw new Error(
        "El nombre del contacto es obligatorio."
      );
    }

    const docRef = coleccion.doc(contactoId);

    const doc = await docRef.get();

    if (!doc.exists) {
      throw new Error("Contacto no encontrado.");
    }

    await docRef.update({
      nombrePersonalizado: nuevoNombre.trim(),
      fechaActualizacion: new Date().toISOString(),
    });

    const actualizado = await docRef.get();

    return {
      ...this.normalizarContacto(actualizado.data()),
      id: actualizado.id,
    };
  }

  // ==========================================
  // MARCAR O QUITAR FAVORITO
  // ==========================================

  static async toggleFavorito(
    contactoId,
    favorito,
    duenoId = null
  ) {
    if (typeof favorito !== "boolean") {
      throw new Error(
        "El estado de favorito debe ser booleano."
      );
    }

    const docRef = coleccion.doc(contactoId);

    return db.runTransaction(async transaction => {
      const doc = await transaction.get(docRef);

      if (!doc.exists) {
        throw new Error("Contacto no encontrado.");
      }

      const datos = doc.data();

      if (duenoId && datos.duenoId !== duenoId) {
        throw new Error("Usuario no autorizado.");
      }

      const cambios = {
        favorito,
        esFavorito: favorito,
        fechaActualizacion: new Date().toISOString(),
      };

      transaction.update(docRef, cambios);

      return {
        ...datos,
        ...cambios,
        id: doc.id,
      };
    });
  }

  // ==========================================
  // MARCAR FAVORITO DESDE UNA CONVERSACIÓN
  // ==========================================

  static async actualizarFavoritoPorUsuario(
    duenoId,
    contactoId,
    favorito
  ) {
    if (!duenoId || !contactoId) {
      throw new Error("Datos incompletos.");
    }

    const contacto =
      await this.buscarPorDuenoYContacto(
        duenoId,
        contactoId
      );

    if (!contacto) {
      throw new Error(
        "Primero debes agregar este usuario a tus contactos."
      );
    }

    return this.toggleFavorito(
      contacto.id,
      favorito,
      duenoId
    );
  }

  // ==========================================
  // OBTENER SOLAMENTE CONTACTOS FAVORITOS
  // ==========================================

  static async obtenerFavoritos(duenoId) {
    const contactos =
      await this.obtenerContactosDeUsuario(
        duenoId
      );

    return contactos.filter(
      contacto => contacto.esFavorito === true
    );
  }

  // ==========================================
  // CONSULTAR SI UN CONTACTO ES FAVORITO
  // ==========================================

  static async esFavorito(duenoId, contactoId) {
    const contacto =
      await this.buscarPorDuenoYContacto(
        duenoId,
        contactoId
      );

    return contacto?.esFavorito === true;
  }

  // ==========================================
  // ELIMINAR CONTACTO
  // ==========================================

  static async eliminar(contactoId) {
    await coleccion.doc(contactoId).delete();
  }
}

module.exports = ContactoRepository;
