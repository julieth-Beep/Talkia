/// Idiomas disponibles para las funciones de voz (notas de voz traducidas y
/// modo cara a cara). Los nombres son los mismos que ya usa Talkia en
/// `idiomaPredeterminado` y que entiende el backend.
const List<String> kIdiomasVoz = [
  'Español',
  'Inglés',
  'Francés',
  'Italiano',
  'Mandarín',
  'Alemán',
  'Portugués',
  'Ruso',
  'Japonés',
  'Coreano',
];

/// Código de idioma que entiende el texto-a-voz del teléfono (flutter_tts).
String codigoTts(String idioma) {
  const mapa = {
    'Español': 'es-ES',
    'Inglés': 'en-US',
    'Francés': 'fr-FR',
    'Italiano': 'it-IT',
    'Mandarín': 'zh-CN',
    'Alemán': 'de-DE',
    'Portugués': 'pt-BR',
    'Ruso': 'ru-RU',
    'Japonés': 'ja-JP',
    'Coreano': 'ko-KR',
  };
  return mapa[idioma] ?? 'es-ES';
}

/// Código de idioma que entiende el reconocimiento de voz del teléfono
/// (speech_to_text), usado en los subtítulos de la videollamada (TAL-14).
String codigoStt(String idioma) {
  const mapa = {
    'Español': 'es_ES',
    'Inglés': 'en_US',
    'Francés': 'fr_FR',
    'Italiano': 'it_IT',
    'Mandarín': 'zh_CN',
    'Alemán': 'de_DE',
    'Portugués': 'pt_BR',
    'Ruso': 'ru_RU',
    'Japonés': 'ja_JP',
    'Coreano': 'ko_KR',
  };
  return mapa[idioma] ?? 'es_ES';
}
