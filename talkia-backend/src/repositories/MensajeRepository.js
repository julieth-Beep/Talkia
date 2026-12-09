const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
const db = require("../config/firebase");

class MensajeRepository {
  static async guardar(mensaje) {
    const docRef = await db.collection("mensajes").add({ ...mensaje });
    return { id: docRef.id, ...mensaje };
  }


  static async obtenerPorConversacion(conversacionId, limit = 50, userId = null) {
    const snapshot = await db
      .collection("mensajes")
      .where("conversacionId", "==", conversacionId)
      .limit(limit * 2)
      .get();

    if (snapshot.empty) return [];

    let mensajes = snapshot.docs.map(doc => ({ id: doc.id, ...doc.data() }));

    // Filtrar los que el usuario ocultó
    if (userId) {
      mensajes = mensajes.filter(
        (m) => !(m.ocultos || []).includes(userId)
      );
    }

    // Ordenar del más nuevo al más viejo
    mensajes.sort((a, b) => {
      const fa = new Date(a.fecha).getTime();
      const fb = new Date(b.fecha).getTime();
      return fb - fa;
    });

    return mensajes.slice(0, limit);
  }

  static async marcarComoLeidos(conversacionId, userId) {
    const snapshot = await db
      .collection("mensajes")
      .where("conversacionId", "==", conversacionId)
      .where("remitenteId", "!=", userId)
      .where("leido", "==", false)
      .get();

    const batch = db.batch();
    snapshot.docs.forEach(doc => {
      batch.update(doc.ref, { leido: true });
    });
    await batch.commit();
  }

  static async eliminarPorConversacion(conversacionId) {
    const snapshot = await db
      .collection("mensajes")
      .where("conversacionId", "==", conversacionId)
      .get();

    if (snapshot.empty) return 0;

    const docs = snapshot.docs;
    let eliminados = 0;

    for (let i = 0; i < docs.length; i += 500) {
      const batch = db.batch();
      docs.slice(i, i + 500).forEach(doc => batch.delete(doc.ref));
      await batch.commit();
      eliminados += Math.min(500, docs.length - i);
    }

    return eliminados;
  }

  static async eliminarPorId(mensajeId) {
    const docRef = db.collection("mensajes").doc(mensajeId);
    const doc = await docRef.get();
    if (!doc.exists) throw new Error("Mensaje no encontrado");
    await docRef.delete();
  }

  static async ocultarParaUsuario(mensajeId, userId) {
    const docRef = db.collection("mensajes").doc(mensajeId);
    const doc = await docRef.get();
    if (!doc.exists) throw new Error("Mensaje no encontrado");

    await docRef.update({
      ocultos: FieldValue.arrayUnion(userId), // 👈 ahora sí existe FieldValue
    });
  }

  static async ocultarTodosDeConversacionParaUsuario(conversacionId, userId) {
    if (!userId) throw new Error("Se requiere userId para vaciar el chat");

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