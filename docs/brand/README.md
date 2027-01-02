# Jarvinho logo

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
