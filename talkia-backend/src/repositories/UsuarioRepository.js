
const db = require("../config/firebase");
const coleccion = db.collection("usuarios");

class UsuarioRepository {
  static async guardar(usuario) {
    const nuevoUsuario = {
      ...usuario,
      enLinea: false,
      ultimaConexion: null,
    };

    const docRef = await coleccion.add(nuevoUsuario);
    return { id: docRef.id, ...nuevoUsuario };
  }

  static async buscarPorCorreo(correo) {
    const snapshot = await coleccion
      .where("correo", "==", correo)
      .get();

    if (snapshot.empty) return null;

    const doc = snapshot.docs[0];

    return {
      id: doc.id,
      ref: doc.ref,
      ...doc.data(),
    };
  }

  static async buscarPorId(id) {
    const doc = await coleccion.doc(id).get();

    if (!doc.exists) return null;

    return {
      id: doc.id,
      ref: doc.ref,
      ...doc.data(),
    };
  }

  static async actualizar(ref, cambios) {
    await ref.update(cambios);
  }

  static async actualizarPorId(id, cambios) {
    const docRef = coleccion.doc(id);

    await docRef.update(cambios);

    const actualizado = await docRef.get();

    return {
      id: actualizado.id,
      ...actualizado.data(),
    };
  }

  static async guardarTokenFCM(id, fcmToken) {
    await coleccion.doc(id).update({ fcmToken });
  }

  // ESTADO DE CONEXIÓN

  static async actualizarPresencia(id, enLinea) {
    if (typeof enLinea !== "boolean") {
      throw new Error("Estado de conexión inválido.");
    }

    const docRef = coleccion.doc(id);
    const ahora = new Date().toISOString();

    await docRef.update({
      enLinea: enLinea,
      ultimaConexion: ahora,
    });

    return {
      id,
      enLinea,
      ultimaConexion: ahora,
    };
  }

  // CONSULTAR ESTADO DE CONEXIÓN

  static async obtenerPresencia(id) {
    const doc = await coleccion.doc(id).get();

    if (!doc.exists) {
      throw new Error("Usuario no encontrado.");
    }

    const datos = doc.data();

    const ultimaConexion = datos.ultimaConexion || null;

    const ultimaActividad = ultimaConexion
      ? new Date(ultimaConexion).getTime()
      : 0;

    const tiempoTranscurrido =
      Date.now() - ultimaActividad;

    // Si pasan 90 segundos sin actividad,
    // se considera que el usuario está desconectado.

    const enLinea =
      datos.enLinea === true &&
      tiempoTranscurrido >= 0 &&
      tiempoTranscurrido < 90000;

    return {
      id: doc.id,
      enLinea,
      ultimaConexion,
    };
  }

  static async listarTodos() {
    const snapshot = await coleccion.get();

    if (snapshot.empty) return [];

    return snapshot.docs.map(doc => ({
      id: doc.id,
      ...doc.data(),
    }));
  }
}

module.exports = UsuarioRepository;
