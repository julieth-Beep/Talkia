const fs = require("fs");
const path = require("path");

class TranscripcionService {
  constructor() {
    this.apiKey = process.env.GROQ_API_KEY;
    this.endpoint = "https://api.groq.com/openai/v1/audio/transcriptions";
    this.model = "whisper-large-v3-turbo";

    this.codigoIdioma = {
      Español: "es",
      Inglés: "en",
      Francés: "fr",
      Italiano: "it",
      Mandarín: "zh",
      Alemán: "de",
      Portugués: "pt",
      Ruso: "ru",
      Japonés: "ja",
      Coreano: "ko",
    };
  }

  async transcribirAudio(rutaAbsolutaAudio, idiomaEsperado = null) {
    if (!this.apiKey) {
      console.warn("⚠️ GROQ_API_KEY no configurada; se omite transcripción.");
      return "";
    }

    if (!fs.existsSync(rutaAbsolutaAudio)) {
      throw new Error(`Archivo de audio no encontrado: ${rutaAbsolutaAudio}`);
    }

    const nombreArchivo = path.basename(rutaAbsolutaAudio);
    const buffer = fs.readFileSync(rutaAbsolutaAudio);
    const blob = new Blob([buffer]);

    const formData = new FormData();
    formData.append("file", blob, nombreArchivo);
    formData.append("model", this.model);
    formData.append("response_format", "json");

    const langCode = idiomaEsperado ? this.codigoIdioma[idiomaEsperado] : null;
    if (langCode) {
      formData.append("language", langCode);
    }

    const response = await fetch(this.endpoint, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${this.apiKey}`,
      },
      body: formData,
    });

    if (!response.ok) {
      const errorText = await response.text();
      throw new Error(`Error transcribiendo audio (${response.status}): ${errorText}`);
    }

    const data = await response.json();
    return (data.text || "").trim();
  }
}

module.exports = new TranscripcionService();