const db = require("../config/firebase");
const { FieldValue } = require("firebase-admin/firestore");

class MensajeRepository {

  // ==========================================
  // GUARDAR MENSAJE
  // ==========================================

  static async guardar(mensaje) {
    const nuevoMensaje = {
      ...mensaje,
      leido: false,
      leidoPor: [],
      ocultos: [],
      fecha: mensaje.fecha || new Date().toISOString(),
    };

    const docRef = await db
      .collection("mensajes")
      .add(nuevoMensaje);

    return {
      id: docRef.id,
      ...nuevoMensaje,
    };
  }

  // ==========================================
  // OBTENER MENSAJE POR ID
  // ==========================================

  static async obtenerPorId(mensajeId) {
    const doc = await db
      .collection("mensajes")
      .doc(mensajeId)
      .get();

    if (!doc.exists) return null;

    return {
      id: doc.id,
      ...doc.data(),
    };
  }

  // ==========================================
  // ACTUALIZAR MENSAJE
  // ==========================================

  static async actualizar(mensajeId, cambios) {
    const docRef = db
      .collection("mensajes")
      .doc(mensajeId);

    await docRef.update(cambios);

    const doc = await docRef.get();

    return {
      id: doc.id,
      ...doc.data(),
    };
  }

  // ==========================================
  // OBTENER MENSAJES DE UNA CONVERSACIÓN
  // ==========================================

  static async obtenerPorConversacion(
    conversacionId,
    limit = 50,
    antes = null,
    userId = null
  ) {
    const limite = Math.min(
      200,
      Math.max(1, parseInt(limit, 10) || 50)
    );

    const consultaBase = db
      .collection("mensajes")
      .where("conversacionId", "==", conversacionId);

    let mensajes;

    try {
      let consulta = consultaBase;

      if (antes) {
        consulta = consulta.where("fecha", "<", antes);
      }

      consulta = consulta.orderBy("fecha", "desc");

      // Si se filtran mensajes ocultos, necesitamos
      // consultar todos los candidatos para completar la página.
      if (!userId) {
        consulta = consulta.limit(limite);
      }

      const snapshot = await consulta.get();

      mensajes = snapshot.docs.map(doc => ({
        id: doc.id,
        ...doc.data(),
      }));

    } catch (error) {
      const detalle = String(error.message || "");

      const faltaIndice =
        error.code === 9 ||
        /FAILED_PRECONDITION|requires an index/i.test(detalle);

      if (!faltaIndice) {
        throw error;
      }

      // Alternativa cuando todavía no existe
      // el índice compuesto en Firebase.
      if (!this._avisoIndice) {
        this._avisoIndice = true;

        console.warn(
          "Falta el índice de mensajes. " +
          "Se utilizará ordenamiento en memoria."
        );
      }

      const snapshot = await consultaBase.get();

      mensajes = snapshot.docs.map(doc => ({
        id: doc.id,
        ...doc.data(),
      }));
    }

    if (antes) {
      const fechaLimite = new Date(antes).getTime();

      mensajes = mensajes.filter(mensaje =>
        new Date(mensaje.fecha).getTime() < fechaLimite
      );
    }

    if (userId) {
      mensajes = mensajes.filter(mensaje =>
        !(mensaje.ocultos || []).includes(userId)
      );
    }

    mensajes.sort((a, b) =>
      new Date(b.fecha).getTime() -
      new Date(a.fecha).getTime()
    );

    return mensajes.slice(0, limite);
  }

  // ==========================================
  // OBTENER ÚLTIMO MENSAJE
  // ==========================================

  static async obtenerUltimoDeConversacion(
    conversacionId
  ) {
    const mensajes = await this.obtenerPorConversacion(
      conversacionId,
      1
    );

    return mensajes[0] || null;
  }

  // ==========================================
  // MARCAR MENSAJES COMO LEÍDOS
  // ==========================================

  static async marcarComoLeidos(
    conversacionId,
    userId
  ) {
    if (!conversacionId || !userId) {
      throw new Error("Datos de lectura incompletos.");
    }

    const conversacion = await db
      .collection("conversaciones")
      .doc(conversacionId)
      .get();

    if (!conversacion.exists) {
      throw new Error("Conversación no encontrada.");
    }

    const datosConversacion = conversacion.data();

    const participantes =
      datosConversacion.participantes || [];

    if (!participantes.includes(userId)) {
      throw new Error("Usuario no autorizado.");
    }

    const esGrupo =
      datosConversacion.tipo === "grupal";

    // Consulta sencilla para evitar índices compuestos.
    const snapshot = await db
      .collection("mensajes")
      .where("conversacionId", "==", conversacionId)
      .get();

    const pendientes = snapshot.docs.filter(doc => {
      const mensaje = doc.data();

      if (mensaje.remitenteId === userId) {
        return false;
      }

      if ((mensaje.ocultos || []).includes(userId)) {
        return false;
      }

      if ((mensaje.leidoPor || []).includes(userId)) {
        return false;
      }

      if (!esGrupo && mensaje.leido === true) {
        return false;
      }

      return true;
    });

    let actualizados = 0;

    // Firestore admite hasta 500 operaciones por lote.
    for (let i = 0; i < pendientes.length; i += 450) {
      const batch = db.batch();

      const bloque = pendientes.slice(i, i + 450);

      bloque.forEach(doc => {
        const cambios = {
          leidoPor: FieldValue.arrayUnion(userId),
        };

        // Confirmación de lectura individual.
        if (!esGrupo) {
          cambios.leido = true;
        }

        batch.update(doc.ref, cambios);
      });

      await batch.commit();

      actualizados += bloque.length;
    }

    return actualizados;
  }

  // ==========================================
  // CONTAR MENSAJES NO LEÍDOS
  // ==========================================

  static async contarNoLeidos(
    conversacionId,
    userId,
    esGrupo = false
  ) {
    const snapshot = await db
      .collection("mensajes")
      .where("conversacionId", "==", conversacionId)
      .get();

    let cantidad = 0;

    for (const doc of snapshot.docs) {
      const mensaje = doc.data();

      if (mensaje.remitenteId === userId) {
        continue;
      }

      if ((mensaje.ocultos || []).includes(userId)) {
        continue;
      }

      if ((mensaje.leidoPor || []).includes(userId)) {
        continue;
      }

      if (!esGrupo && mensaje.leido === true) {
        continue;
      }

      cantidad++;
    }

    return cantidad;
  }

  // ==========================================
  // CONTAR MENSAJES PENDIENTES POR CONVERSACIÓN
  // ==========================================

  static async obtenerNoLeidosPorUsuario(userId) {
    const snapshot = await db
      .collection("conversaciones")
      .where("participantes", "array-contains", userId)
      .get();

    const conteos = {};

    for (const doc of snapshot.docs) {
      const conversacion = doc.data();

      conteos[doc.id] = await this.contarNoLeidos(
        doc.id,
        userId,
        conversacion.tipo === "grupal"
      );
    }

    return conteos;
  }

  // ==========================================
  // ELIMINAR TODOS LOS MENSAJES
  // ==========================================

  static async eliminarPorConversacion(
    conversacionId
  ) {
    const snapshot = await db
      .collection("mensajes")
      .where("conversacionId", "==", conversacionId)
      .get();

    if (snapshot.empty) return 0;

    const docs = snapshot.docs;

    let eliminados = 0;

    for (let i = 0; i < docs.length; i += 450) {
      const batch = db.batch();

      const bloque = docs.slice(i, i + 450);

      bloque.forEach(doc => {
        batch.delete(doc.ref);
      });

      await batch.commit();

      eliminados += bloque.length;
    }

    return eliminados;
  }

  // ==========================================
  // ELIMINAR MENSAJE POR ID
  // ==========================================

  static async eliminarPorId(mensajeId) {
    const docRef = db
      .collection("mensajes")
      .doc(mensajeId);

    const doc = await docRef.get();

    if (!doc.exists) {
      throw new Error("Mensaje no encontrado.");
    }

    await docRef.delete();

    return true;
  }

  // ==========================================
  // ELIMINAR MENSAJE SOLO PARA UN USUARIO
  // ==========================================

  static async ocultarParaUsuario(
    mensajeId,
    userId
  ) {
    const docRef = db
      .collection("mensajes")
      .doc(mensajeId);

    const doc = await docRef.get();

    if (!doc.exists) {
      throw new Error("Mensaje no encontrado.");
    }

    await docRef.update({
      ocultos: FieldValue.arrayUnion(userId),
    });

    return true;
  }

  // "Vaciar chat solo para mí": agrega userId a 'ocultos' en todos los mensajes de la conversación
  static async ocultarTodosDeConversacionParaUsuario(conversacionId, userId) {
    if (!userId) throw new Error("Se requiere userId para vaciar el chat");
    if (!FieldValue || typeof FieldValue.arrayUnion !== "function") {
      throw new Error("FieldValue.arrayUnion no está disponible en Firestore");
    }

    const snapshot = await db
      .collection("mensajes")
      .where("conversacionId", "==", conversacionId)
      .get();

    if (snapshot.empty) return 0;

    const docs = snapshot.docs;
    let actualizados = 0;

    for (let i = 0; i < docs.length; i += 500) {
      const batch = db.batch();
      const chunk = docs.slice(i, i + 500);
      chunk.forEach((doc) => {
        batch.update(doc.ref, {
          ocultos: FieldValue.arrayUnion(userId),
        });
      });
      await batch.commit();
      actualizados += chunk.length;
    }

    return actualizados;
  }
}

module.exports = MensajeRepository;
