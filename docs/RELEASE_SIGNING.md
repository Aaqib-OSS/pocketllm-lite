# Release signing and updates

State on 2026-12-29, version 1.0.70.

## Who signs what

| Where you get Blorple | Signed with | Certificate SHA-256 |
| --- | --- | --- |
| [GitHub Releases](https://github.com/blorpleapp/blorple/releases/latest) and Obtainium | The Blorple production key (RSA 4096), since v1.0.60 | `C8:E8:E1:21:98:BC:B2:A4:6D:DF:EA:C5:33:5F:C6:E3:34:22:D0:C0:E8:C4:1F:80:DE:1D:49:E3:F0:8F:80:64` |
| Google Play | A key that Google made and keeps (Play App Signing) | Shown by Google Play |

The production key is on the maintainer's computer, outside the repository.
Releases are built and signed there. The three APKs of v1.0.70 carry the
certificate above and Android's v2 signature.

Every release has a `SHA256SUMS.txt`. The certificate is also in
[SECURITY.md](../SECURITY.md).

## Which updates install over which version

| From | To a newer GitHub APK | What to do |
| --- | --- | --- |
| v1.0.65 or later, from GitHub | Installs as an update, data stays | Nothing |
| v1.0.64 or earlier | Installs as a second app, because the package name changed to `app.blorple.android` | Move your data, see below |
| Google Play | Android refuses it, the keys differ | Stay on Google Play, or move your data |

### Moving your data

1. Old app: **Settings > Chats & Local Data**, export an encrypted backup and
   keep its password.
2. Copy the file out of the app, for example to Files or a computer.
3. Install the new app and check the APK against `SHA256SUMS.txt`.
4. New app: import the backup, and look at your chats, notes and documents.
5. Remove the old app. Models are not in the backup; download them again.

If both apps have the same package name (GitHub and Google Play), the old one
has to be removed before step 3. Copy the backup somewhere safe first.

## Checking an APK

```bash
sha256sum -c SHA256SUMS.txt --ignore-missing
apksigner verify --print-certs Blorple-v1.0.70-arm64-v8a.apk
```

The certificate digest has to match the table above.

## Building a release (maintainer)

```bash
# Needs android/key.properties or the four ANDROID_* variables
flutter build apk --split-per-abi --release -Prelease.requireSigning=true

# Fails if the signer is a debug certificate (needs ANDROID_HOME)
node scripts/release/verify-apk-signature.mjs build/app/outputs/flutter-apk/*-release.apk

# Checksums to publish
node scripts/release/checksums.mjs build/app/outputs/flutter-apk/SHA256SUMS.txt \
  build/app/outputs/flutter-apk/*-release.apk
```

`requireSigning` stops the build instead of falling back to the debug key.
Then go through [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) and
[RELEASE_SMOKE_TEST.md](RELEASE_SMOKE_TEST.md).

**Signature check in the app.** A build made this way runs only when it is
signed by a certificate listed in
`android/app/src/main/kotlin/com/pocketllm/pocketllm_lite/SignatureGuard.kt` or
installed by Google Play. If you sign builds with your own key, add its
fingerprint there.

**Keep two offline copies of the key.** Without it no GitHub user can update
again.

**Not set up:** `.github/workflows/release.yml` can build and sign on GitHub
once the key is stored in a protected `release` environment. It has not been.

## Earlier problems, now closed

| Problem | How it ended |
| --- | --- |
| Releases up to v1.0.58 were signed with an Android debug certificate (`f11e9769...bedbe3b5`) | Production key since v1.0.60. That release carried a rotation from the old certificate, so Android 9 and newer took it as an update |
| `upload-keystore.jks` and `android/key.properties.bak` were in the public history | No sampled release used that key, and the production key is a different one. Never use the old file. Details in [SIGNING_INCIDENT.md](SIGNING_INCIDENT.md) |
| A build without the key was silently signed with the debug key | `requireSigning` stops it, and `test/regressions/no_committed_secrets_test.dart` fails if key files are tracked |
