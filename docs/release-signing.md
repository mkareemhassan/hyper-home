# Release signing (APK)

## Where the key lives

The release keystore is **not** in the repository. It is stored as GitHub Actions secrets on
`mkareemhassan/hyper-home` (Settings → Secrets and variables → Actions):

| Secret | What it holds |
| --- | --- |
| `HH_KEYSTORE_BASE64` | the whole `release.jks` file, base64 encoded |
| `HH_STORE_PASSWORD` | keystore (store) password |
| `HH_KEY_ALIAS` | key alias inside the keystore |
| `HH_KEY_PASSWORD` | password of that key |

The build workflow (`.github/workflows/build.yml`, step "Release signing key") decodes the keystore
to `android/release.jks` and patches `android/app/build.gradle` to sign release builds with it.
If the secret is missing the build fails on purpose instead of producing an unsigned or debug-signed APK.

## Certificate

```
subject : C=EG, ST=Beni Suef, L=Beni Suef, O=Hyper Home, OU=Hyper Home, CN=Hyper Home
SHA-256 : AD:9F:B0:96:F8:9D:D6:B0:A0:08:F6:FB:94:51:9A:1B:A2:FB:C1:73:42:2E:39:B6:52:10:80:FC:2F:75:AB:7D
valid   : 2026-12-07 to 2056-11-29
```

Every APK published at https://hyperhome-eg.com/app.apk must carry exactly this certificate.
Android refuses to install an APK over an installed app signed with a different key.

## Back up the key

Run the **keystore-backup** workflow (Actions → keystore-backup → Run workflow). It builds
`hyper-home-keystore-backup` containing `release.jks` and a `README.txt` with the passwords and the
certificate fingerprint. Download it, keep it somewhere safe and offline, then delete the artifact
(it expires after one day anyway).

Losing this key means no future version can be installed over the app that is already on people's
phones: every user would have to uninstall and install again.

## Custody today (2026-12-10)

- There is one backup so far, in the owner's Google Drive, folder
  `Hyper Home - مفتاح توقيع التطبيق (نسخة احتياطية)`:
  https://drive.google.com/drive/folders/1rr5SENUf3LWNlADf0m8YBhf6lYkPz4pp
- That zip holds `release.jks` **and** its passwords (`README.txt`) in one file. That is deliberate:
  it is a recovery artifact, not a working copy. The folder is private to the owner, nothing is
  shared, and no link sharing exists on the file.
- The durable state we want is two copies: this Drive copy, plus an encrypted offline copy the owner
  controls (USB stick or an encrypted archive kept off the cloud), with the passwords held separately
  in a password manager rather than only inside the zip.
- Do not delete or overwrite the Drive copy while adding the offline copy. Adding a second copy is
  not a reason to remove the first.
- The `keystore-backup` workflow is what produced that zip. It can export the private key and its
  passwords in a single run, so it should not stay permanently available once the offline copy is
  verified.

## versionCode must always increase

Android refuses an APK whose `versionCode` is not greater than the installed one, and the failure
looks the same to the user as a signature problem ("uninstall the old app first").

- `versionCode` is the `+N` part of `version:` in `pubspec.yaml`.
- Scheme: `major * 10000 + minor * 100 + patch`, so `1.11.7` → `11107`. It always grows.
- Keep `app-version.json` in step with it: `latest` = versionCode, `version` = version name.
- The workflow step "Guard version code" reads the published `app-version.json` and fails the build
  if the new code is not greater than the published one.

## History: why updates broke in December 2026

- Builds before 2026-12-07 15:21 UTC had no signing config, so Flutter signed them with the Android
  **debug** key, and each CI run generates a fresh one. Every install was effectively a different
  signature.
- The versionCode also went backwards: `1.1.0+2002` and `1.11.0+2111` were published, then the
  scheme switched to `1.11.3+114` … `1.11.6+117`.
- Result: an installed app could not be updated by the new APK, and the phone asked the user to
  uninstall first. From `1.11.7+11107` onward the key is fixed and the code is above every earlier
  value, so updates install over the old app.
