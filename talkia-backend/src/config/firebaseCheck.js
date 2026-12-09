const db = require("./firebase");

// ¿El error viene de credenciales rechazadas por Google?
function esErrorCredenciales(error) {
  const msg = String((error && error.message) || "");
  return (
    (error && error.code === 16) ||
    /UNAUTHENTICATED|invalid authentication credentials|invalid_grant|Invalid JWT/i.test(msg)
  );
}

const MENSAJE_CREDENCIALES =
  "El servidor no pudo autenticarse con Firebase. Genera una nueva llave en " +
  "Firebase > Configuración del proyecto > Cuentas de servicio y reemplaza " +
  "talkia-backend/config/serviceAccountKey.json.";

// Prueba real contra Firestore al arrancar, para detectar el problema de inmediato
async function verificarConexionFirebase() {
  try {
    await db.collection("usuarios").limit(1).get();
    console.log("✅ Conexión con Firestore verificada correctamente.");
    return true;
  } catch (error) {
    if (esErrorCredenciales(error)) {
      console.error("\n❌ FIREBASE RECHAZÓ LAS CREDENCIALES (16 UNAUTHENTICATED).");
      console.error("   La llave de config/serviceAccountKey.json fue revocada, eliminada");
      console.error("   o no pertenece al proyecto. Solución:");
      console.error("   1) Firebase Console > Configuración del proyecto > Cuentas de servicio");
      console.error("   2) 'Generar nueva clave privada'");
      console.error("   3) Reemplaza talkia-backend/config/serviceAccountKey.json y reinicia.");
      console.error("   (Si el reloj del PC está desfasado, sincronízalo también.)\n");
    } else {
      console.error("⚠️ No se pudo verificar Firestore:", error.message);
    }
    return false;
  }
}

module.exports = { verificarConexionFirebase, esErrorCredenciales, MENSAJE_CREDENCIALES };
