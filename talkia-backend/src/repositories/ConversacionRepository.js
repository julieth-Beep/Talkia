const db = require("../config/firebase");
const { FieldValue } = require("firebase-admin/firestore");   // antes: const admin = require("firebase-admin");

class ConversacionRepository {

  static async crear(participantes, tipo = "individual") {
    const nuevaConv = {
      participantes: participantes,
      tipo: tipo,
      fechaCreacion: new Date().toISOString(),
      fechaActualizacion: new Date().toISOString(),
      ultimoMensaje: "",
      ultimoMensajeTraducido: {},
    };

    const docRef = await db.collection("conversaciones").add(nuevaConv);
    return { id: docRef.id, ...nuevaConv };
  }

  static async crearGrupo({ nombre, creadorId, participantes, fotoUrl = "" }) {
    const nuevaConv = {
      participantes: participantes,
      tipo: "grupal",
      nombre: nombre,
      creadorId: creadorId,
      foto_url: fotoUrl,
      fechaCreacion: new Date().toISOString(),
      fechaActualizacion: new Date().toISOString(),
      ultimoMensaje: "",
      ultimoMensajeTraducido: {},
    };

    const docRef = await db.collection("conversaciones").add(nuevaConv);
    return { id: docRef.id, ...nuevaConv };
  }

  // Obtener todas las conversaciones de un usuario
  static async obtenerConversacionesDeUsuario(uid) {
    const snapshot = await db
      .collection("conversaciones")
      .where("participantes", "array-contains", uid)
      .get();

    if (snapshot.empty) return [];

    const conversaciones = snapshot.docs.map(doc => ({ id: doc.id, ...doc.data() }));

    // Ordenar en memoria (evita índice compuesto)
    conversaciones.sort((a, b) =>
      (b.fechaActualizacion || "").localeCompare(a.fechaActualizacion || "")
    );

    return conversaciones;
  }

  // Actualizar el último mensaje de una conversación
  static async actualizarUltimoMensaje(conversacionId, mensaje, textoTraducido) {
    await db.collection("conversaciones").doc(conversacionId).update({
      ultimoMensaje: mensaje,
      ultimoMensajeTraducido: textoTraducido,
      fechaActualizacion: new Date().toISOString()
    });
  }

  // Obtener conversación por ID
  static async obtenerPorId(id) {
    const doc = await db.collection("conversaciones").doc(id).get();
    if (!doc.exists) return null;
    return { id: doc.id, ...doc.data() };
  }

  // Buscar conversación 1 a 1 entre dos usuarios
  static async obtenerConversacionEntre(uid1, uid2) {
    const snapshot = await db
      .collection("conversaciones")
      .where("participantes", "array-contains", uid1)
      .where("tipo", "==", "individual")
      .get();

    for (const doc of snapshot.docs) {
      const data = doc.data();
      if (data.participantes.includes(uid2) && data.participantes.length === 2) {
        return { id: doc.id, ...data };
      }
    }
    return null;
  }

  static async eliminar(id) {
    await db.collection("conversaciones").doc(id).delete();
  }

  static async actualizarDatosGrupo(conversacionId, cambios) {
  await db.collection("conversaciones").doc(conversacionId).update(cambios);
  const doc = await db.collection("conversaciones").doc(conversacionId).get();
  return { id: doc.id, ...doc.data() };
}

static async agregarParticipante(conversacionId, uid) {
  await db.collection("conversaciones").doc(conversacionId).update({
    participantes: FieldValue.arrayUnion(uid),
  });
}

static async quitarParticipante(conversacionId, uid) {
  await db.collection("conversaciones").doc(conversacionId).update({
    participantes: FieldValue.arrayRemove(uid),
  });
}
}

module.exports = ConversacionRepository;