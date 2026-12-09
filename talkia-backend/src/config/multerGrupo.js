const multer = require("multer");
const path = require("path");
const fs = require("fs");
const { v4: uuidv4 } = require("uuid");

const carpetaDestino = path.join(__dirname, "../../uploads/fotos_perfil_grupo");

// multer no crea la carpeta cuando destination es una función
fs.mkdirSync(carpetaDestino, { recursive: true });

const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    cb(null, carpetaDestino);
  },
  filename: (req, file, cb) => {
    let extension = path.extname(file.originalname).toLowerCase();
    if (!extension || extension === ".") {
      extension = ".jpg";
    }
    cb(null, `${uuidv4()}${extension}`);
  },
});

// Permisivo: Flutter con MultipartFile.fromBytes manda "application/octet-stream"
const fileFilter = (req, file, cb) => {
  console.log("📷 [Grupo] Archivo recibido:", file.originalname, "|", file.mimetype);

  const extensionesImagen = [
    ".jpg", ".jpeg", ".png", ".gif", ".webp",
    ".bmp", ".heic", ".heif", ".svg", ".tiff", ".ico",
  ];

  const extension = path.extname(file.originalname).toLowerCase();

  const esImagen =
    file.mimetype.startsWith("image/") ||
    extensionesImagen.includes(extension) ||
    !file.mimetype ||
    file.mimetype === "application/octet-stream";

  if (esImagen) {
    cb(null, true);
  } else {
    cb(new Error("Solo se permiten imágenes"), false);
  }
};

const upload = multer({
  storage,
  fileFilter,
  limits: { fileSize: 10 * 1024 * 1024 },
});

module.exports = upload;