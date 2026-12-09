const { initializeApp, cert, getApps } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const path = require("path");
const fs = require("fs");

// ─── CARGA DE CREDENCIALES ─────────────────────────────────────────
// Orden de prioridad:
//   1. Variable FIREBASE_SERVICE_ACCOUNT (JSON o base64) -> ideal para Render
//   2. Archivo config/serviceAccountKey.json              -> uso local
function cargarCredenciales() {
  const crudo = process.env.FIREBASE_SERVICE_ACCOUNT;
  let cuenta;

  if (crudo && crudo.trim()) {
    const texto = crudo.trim().startsWith("{")
      ? crudo.trim()
      : Buffer.from(crudo.trim(), "base64").toString("utf8");
    cuenta = JSON.parse(texto);
  } else {
    const ruta = path.join(__dirname, "../../config/serviceAccountKey.json");
    if (!fs.existsSync(ruta)) {
      throw new Error(
        "No se encontró config/serviceAccountKey.json ni la variable FIREBASE_SERVICE_ACCOUNT."
      );
    }
    cuenta = JSON.parse(fs.readFileSync(ruta, "utf8"));
  }

  // Si la llave llegó con "\\n" literales (pasa al copiarla a variables de entorno)
  if (cuenta.private_key) {
    cuenta.private_key = cuenta.private_key.replace(/\\n/g, "\n");
  }
  return cuenta;
}

// Inicializa la conexión con Firebase (solo una vez en todo el proyecto)
if (getApps().length === 0) {
  const cuenta = cargarCredenciales();
  initializeApp({
    credential: cert(cuenta),
    projectId: cuenta.project_id,
  });
  console.log(
    `🔥 Firebase inicializado (proyecto: ${cuenta.project_id}, llave: ${String(
      cuenta.private_key_id || ""
    ).slice(0, 8)}…)`
  );
}

// Referencia a Firestore para usarla en el resto del proyecto
const db = getFirestore();

module.exports = db;
