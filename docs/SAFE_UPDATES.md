# Safe updates and rollback / Atualizações seguras e rollback

> Backlog #22. Implementation: `lib/features/update/update_check.dart`.

## How an update is verified

1. The app reads the latest GitHub Release of `DEVcatropa/jarvinho`.
2. If the tag is not newer than the installed version, nothing happens.
3. The release must contain an `.apk` asset **and** a checksum asset named
   exactly `<apk name>.sha256` (the release workflow writes it with
   `sha256sum` from the built APK). A checksum for any other file, a
   malformed checksum, or a missing checksum refuses the update.
4. Both assets must download over HTTPS from `github.com`,
   `objects.githubusercontent.com` or
   `release-assets.githubusercontent.com`; any other host is refused.
5. The APK is size-capped, downloaded, and its SHA-256 is compared
   (constant-time) with the published checksum. **On mismatch the update
   is refused and the bytes are discarded** — there is no "install
   anyway" path in code.
6. Android additionally refuses an APK signed with a different key than
   the installed app, so a substituted binary cannot replace Jarvinho
   even if it were sideloaded manually.

Note: APK and checksum come from the same release, so the hash proves the
download was not tampered with in transit or by a mirror; it does not
protect against a compromised release pipeline. Keep the signing key and
the GitHub account protected (2FA).

## Rollback / Voltar para a versão anterior

Android does not allow installing an older version over a newer one
(versionCode downgrade is blocked), so rollback is a reinstall:

1. **Before updating**, keep the previous release APK (and its `.sha256`)
   somewhere safe — that file is your rollback.
2. If the new version misbehaves, first try clearing the app cache
   (Settings → Apps → Jarvinho → Storage → Clear cache). This keeps data.
3. To roll back: uninstall Jarvinho, then install the previous APK.
   Verify it first: `sha256sum jarvinho-vX.Y.Z.apk` must match the
   `.sha256` file from that release.
4. Uninstalling deletes local data (settings, memory, chat history, MCP
   servers, checkpoints) and secure-storage keys. Re-enter provider keys
   after reinstalling; keys are never backed up by the app, by design.
5. If the bad version is still the "latest" release, the app will offer
   it again — decline until a fixed release is published. Maintainers:
   publish a fixed patch release instead of deleting the bad one silently,
   and note the problem in the changelog.

## Maintainer checklist for a release

- Tag `vX.Y.Z` only from a green `main`; the workflow runs analyze+test,
  builds the signed APK, writes `jarvinho-vX.Y.Z.apk.sha256` and attaches
  both to the release.
- Never replace an asset in an existing release: publish a new version.
  Replacing bytes under the same tag breaks the checksum contract users
  already verified.
- Keep the same signing key for every release; losing it means users must
  uninstall/reinstall (data loss) to update.
