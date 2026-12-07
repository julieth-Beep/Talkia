const fetch = require("node-fetch");

// MyMemory rechaza consultas de más de 500 caracteres
const MAX_CHARS = 450;

const normalizar = (s) =>
  String(s || "")
    .trim()
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "");

class TraduccionService {
  constructor() {
    this.idiomas = {
      "Español": "es",
      "Inglés": "en",
      "Francés": "fr",
      "Italiano": "it",
      "Mandarín": "zh",
      "Alemán": "de",
      "Portugués": "pt",
      "Ruso": "ru",
      "Japonés": "ja",
      "Coreano": "ko"
    };

    // Nombres normalizados (sin tildes, en minúscula) y alias -> código
    this.mapaCodigos = {};
    Object.entries(this.idiomas).forEach(([nombre, codigo]) => {
      this.mapaCodigos[normalizar(nombre)] = codigo;
      this.mapaCodigos[codigo] = codigo;
    });
    Object.assign(this.mapaCodigos, {
      spanish: "es",
      english: "en",
      french: "fr",
      italian: "it",
      mandarin: "zh",
      chinese: "zh",
      german: "de",
      portuguese: "pt",
      russian: "ru",
      japanese: "ja",
      korean: "ko",
    });

    this.apiUrl = "https://api.mymemory.translated.net";
    console.log("✅ TraduccionService inicializado con MyMemory");
  }

  // Devuelve el código ISO ("es", "en"...) o null si no se reconoce
  codigo(idioma) {
    return this.mapaCodigos[normalizar(idioma)] || null;
  }

  // Compara dos idiomas sin importar tildes, mayúsculas o si vienen como nombre/código
  mismoIdioma(a, b) {
    const ca = this.codigo(a);
    const cb = this.codigo(b);
    return !!ca && ca === cb;
  }

  // Versión "compatible": si algo falla, devuelve el texto original (para mensajes de texto)
  async traducir(texto, idiomaDestino, idiomaOrigen = "es") {
    try {
      return await this.traducirEstricto(texto, idiomaDestino, idiomaOrigen);
    } catch (error) {
      console.error("❌ Error en traducción:", error.message);
      return texto;
    }
  }

  // Versión estricta: lanza error si no se pudo traducir de verdad
  async traducirEstricto(texto, idiomaDestino, idiomaOrigen = "es") {
    if (!texto || texto.trim() === "") return texto;

    const target = this.codigo(idiomaDestino);
    const source = this.codigo(idiomaOrigen);

    if (!target) throw new Error(`Idioma destino no soportado: "${idiomaDestino}"`);
    if (!source) throw new Error(`Idioma origen no soportado: "${idiomaOrigen}"`);
    if (source === target) return texto;

    console.log(`📝 Traduciendo (${texto.length} chars) de ${source} a ${target}`);

    const trozos = this._dividir(texto.trim());
    const traducidos = [];
    for (const trozo of trozos) {
      traducidos.push(await this._traducirTrozo(trozo, source, target));
    }

    const resultado = traducidos.join(" ").trim();
    console.log(`✅ Traducción exitosa: "${resultado}"`);
    return resultado;
  }

  async _traducirTrozo(texto, source, target) {
    const langpair = `${source}|${target}`;
    const url = `${this.apiUrl}/get?q=${encodeURIComponent(texto)}&langpair=${langpair}`;

    const response = await fetch(url);
    if (!response.ok) throw new Error(`HTTP error! status: ${response.status}`);

    const data = await response.json();

    // MyMemory responde 200 en HTTP aunque falle; el estado real viene en responseStatus
    const status = Number(data.responseStatus);
    const traducido = data.responseData && data.responseData.translatedText;

    if (status !== 200) {
      throw new Error(
        `MyMemory (${data.responseStatus}): ${data.responseDetails || traducido || "sin detalle"}`
      );
    }
    if (!traducido) throw new Error("MyMemory no devolvió traducción");
    if (/^(MYMEMORY WARNING|PLEASE SELECT TWO DISTINCT|INVALID (SOURCE|TARGET) LANGUAGE|QUERY LENGTH LIMIT)/i.test(traducido)) {
      throw new Error(`MyMemory: ${traducido}`);
    }

    return traducido;
  }

  // Divide el texto en trozos de máximo MAX_CHARS, cortando por frases (o por palabras si hace falta)
  _dividir(texto) {
    const frases = texto.split(/(?<=[.!?])\s+/);
    const trozos = [];
    let actual = "";

    for (const frase of frases) {
      if (frase.length > MAX_CHARS) {
        if (actual) {
          trozos.push(actual);
          actual = "";
        }
        let temp = "";
        for (const palabra of frase.split(/\s+/)) {
          if ((temp + " " + palabra).trim().length > MAX_CHARS) {
            if (temp) trozos.push(temp);
            temp = palabra;
          } else {
            temp = (temp + " " + palabra).trim();
          }
        }
        if (temp) trozos.push(temp);
        continue;
      }

      if ((actual + " " + frase).trim().length > MAX_CHARS) {
        if (actual) trozos.push(actual);
        actual = frase;
      } else {
        actual = (actual + " " + frase).trim();
      }
    }

    if (actual) trozos.push(actual);
    return trozos;
  }

  // MyMemory no detecta idioma por separado.
  // Usamos el idioma predeterminado del REMITENTE (guardado en su perfil)
  // en vez de intentar adivinarlo con reglas poco confiables.
  async detectarIdioma(texto, idiomaRemitente = "Español") {
    return this.codigo(idiomaRemitente) || "es";
  }
}

module.exports = new TraduccionService();