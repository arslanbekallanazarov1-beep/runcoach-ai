# Android Release Signing Guide

Release builds (`flutter build appbundle --release` / `flutter build apk --release`) require a release signing keystore configured in `frontend/android/key.properties`. Release builds intentionally fail if `key.properties` is missing, so an unsigned or debug-signed artifact can never be uploaded to Google Play by accident.

> **Never commit `*.jks`, `*.keystore`, or `android/key.properties` to git.** All of them are ignored by `.gitignore`.

## 1. Generate a release upload keystore (one-time)

Run on your local machine (outside the repo, e.g. in `~/keystores/`):

```bash
mkdir -p ~/keystores
keytool -genkey -v \
  -keystore ~/keystores/runcoach-upload-keystore.jks \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias upload
```

Store the keystore file and both passwords in a password manager / encrypted backup. If lost, you will need to request an upload key reset in Google Play Console (with Play App Signing enabled).

## 2. Create `frontend/android/key.properties`

Create `frontend/android/key.properties` (ignored by git):

```properties
storePassword=<YOUR_STORE_PASSWORD>
keyPassword=<YOUR_KEY_PASSWORD>
keyAlias=upload
storeFile=/absolute/path/to/runcoach-upload-keystore.jks
```

## 3. Build the release Android App Bundle (`.aab`)

Default mobile API URL is `https://runcoach-ai-backend.onrender.com` (see `frontend/lib/services/run_analysis_service.dart`). Override with `--dart-define=API_BASE_URL=...` if your production Render URL differs:

```bash
cd frontend
flutter build appbundle --release \
  --dart-define=API_BASE_URL=https://<your-render-service>.onrender.com
```

Output bundle: `frontend/build/app/outputs/bundle/release/app-release.aab`.

## 4. Verify signing

```bash
jarsigner -verify -verbose -certs frontend/build/app/outputs/bundle/release/app-release.aab | tail -20
```
