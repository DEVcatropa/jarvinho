# Jarvinho on iPhone / iOS

The `ios/` project now exists: bundle id `io.github.devcatropa.jarvinho`
(same as Android), deployment target iOS 15.0, app icon set (PNG icons are not committed; regenerate with
`flutter create --platforms=ios .` on a Mac or add icons in Xcode), and usage descriptions for microphone, speech recognition, camera
and photo library (English in `Info.plist`, Portuguese in
`ios/Runner/pt-BR.lproj/InfoPlist.strings`).

## Routes to an iPhone today

1. **Web / PWA (works now, no Apple account).** Open
   https://devcatropa.github.io/jarvinho/ in Safari and use
   Share → Add to Home Screen. Voice input depends on Safari's speech
   support and may be limited; text chat, GitHub panel and settings work.
2. **TestFlight / App Store (needs Alexander's Apple Developer account).**
   Requires the paid Apple Developer Program, signing certificates and
   provisioning profiles, an App Store Connect app record with the bundle
   id above, privacy labels (microphone/speech/camera are used only when
   tapped; API keys stay in the device keychain), and review. Builds can
   be produced on a Mac with Xcode or a macOS CI runner with signing
   secrets.
3. **Unsigned simulator build in CI (no account).** A macOS runner can
   compile for the simulator to prove the iOS target builds. It cannot
   produce an installable `.ipa` for a real iPhone without signing.

## Proposed macOS CI job (add manually — automation cannot push workflows)

```yaml
  ios-simulator:
    runs-on: macos-latest
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - name: Install Flutter (stable)
        run: |
          git clone --depth 1 --branch stable https://github.com/flutter/flutter.git "$RUNNER_TEMP/flutter"
          echo "$RUNNER_TEMP/flutter/bin" >> "$GITHUB_PATH"
      - run: flutter pub get --enforce-lockfile
      - run: flutter build ios --simulator --no-codesign
```

## Still needs Alexander

- Apple Developer Program membership and signing (certificates, profiles,
  App Store Connect record) for TestFlight/App Store.
- A Mac with Xcode (or macOS CI with signing secrets) to archive and upload.
- On-device test of microphone/speech/camera permission prompts.
