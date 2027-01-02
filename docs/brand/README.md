# Jarvinho logo and wordmark

`jarvinho-wordmark.svg` is the lockup: mascot + stylized lowercase
"jarvinho" lettering (heavy, tight tracking, teal-to-indigo gradient,
normal dot over the i, no underline). Letters are paths, so it renders identically on light and dark backgrounds with no
webfont. It heads both READMEs; the app mirrors it in
`lib/core/brand/jarvinho_wordmark.dart` (chat AppBar and home menu).
Regenerate with `python3 tool/generate_wordmark.py` (needs fontTools and
Noto Sans Black).

`mascote-jarvinho.svg` is the source of truth: a friendly, sarcastic robot
winking (one bright eye, one wink, asymmetric smirk), with a yellow
speech-dot antenna on a teal-to-indigo gradient. Big shapes only, so it
stays legible from 512 px down to a 32 px favicon, on light and dark
backgrounds.

Regenerate every app icon (Android mipmaps, iOS AppIcon set, web/PWA,
favicon, fastlane, Windows `.ico`) from the same geometry:

```sh
pip install Pillow
python3 tool/generate_icons.py
```
