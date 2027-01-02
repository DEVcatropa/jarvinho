/// Real-time translation prompt + language pairs (AI translates, TTS speaks).
const translatorPairs = [('pt', 'en'), ('en', 'pt'), ('pt', 'es'), ('es', 'pt'), ('en', 'es')];
String translatePrompt(String text, String from, String to) =>
    'Translate from $from to $to, only the translation, natural everyday speech:\n$text';
