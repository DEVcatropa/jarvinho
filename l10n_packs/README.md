# Language packs

Jarvinho ships with six languages built in: English, Português (Brasil), Español, Français, 日本語 and 中文.
Every other language is a **language pack**: a small JSON file in this folder that the app downloads when a user picks it in **Settings → More languages…**.

The app downloads packs from:

```
https://raw.githubusercontent.com/DEVcatropa/jarvinho/main/l10n_packs/<locale>.json
```

## Add a language

1. Pick the locale code, for example `de`, `it`, `ko` or `pt_PT` (`xx` or `xx_YY`). The language must be one that Flutter's Material widgets support.
2. Copy the keys from [`lib/l10n/app_en.arb`](../lib/l10n/app_en.arb), the English template. Skip the keys that start with `@`.
3. Create `l10n_packs/<locale>.json`:

```json
{
  "schema": 1,
  "locale": "de",
  "name": "Deutsch",
  "strings": {
    "navChat": "Chat",
    "navSettings": "Einstellungen",
    "errorMessage": "Fehler: {message}"
  }
}
```

4. Open a pull request. You don't need to translate every key: missing ones fall back to English.

## Rules (the app rejects the whole pack if one is broken)

Packs are **data only**. The app never runs anything from them, and it checks them strictly:

- Only the fields `schema`, `locale`, `name` and `strings`. `schema` is `1`. `locale` matches the file name.
- `name` is the language's own name, at most 40 characters.
- Every key in `strings` must exist in `app_en.arb`. Unknown keys are rejected.
- Every value is plain text, 1 to 500 characters. No HTML or `<` `>`, no `javascript:`/`data:`/`file:` links, no control characters and no bidirectional-override characters.
- Placeholders like `{message}` or `{count}` must be exactly the same as in English: same names, none missing, none extra. Other `{` or `}` characters are not allowed (no ICU plural syntax).
- The file is at most 256 KB.

Reviewers: a pack changes only text on screen, but please still read it. Check that it is a real translation and contains nothing offensive or misleading (for example, a fake "enter your password here" label).
