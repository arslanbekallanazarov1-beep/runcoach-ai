# Android Release & Google Play Guide

Release builds (`flutter build appbundle --release` / `flutter build apk --release`) require a release signing keystore configured in `frontend/android/key.properties`. Release builds intentionally fail at Gradle configuration time if `key.properties` is missing (`frontend/android/app/build.gradle.kts`), so an unsigned or debug-signed artifact can never be uploaded to Google Play by accident.

> **Never commit `*.jks`, `*.keystore`, or `android/key.properties` to git.** All of them are ignored by `.gitignore` and `frontend/android/.gitignore`.

## 1. Generate a release upload keystore (one-time)

Run on your local machine **outside the repo** (e.g. in `~/keystores/`):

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

Create `frontend/android/key.properties` locally (ignored by git):

```properties
storePassword=<YOUR_STORE_PASSWORD>
keyPassword=<YOUR_KEY_PASSWORD>
keyAlias=upload
storeFile=/Users/<your-user>/keystores/runcoach-upload-keystore.jks
```

## 3. Build the release Android App Bundle (`.aab`)

Target SDK is `36` (Android 16, Google Play requirement). Default mobile API URL is `https://runcoach-ai-backend.onrender.com` (see `frontend/lib/services/run_analysis_service.dart`). Override with `--dart-define=API_BASE_URL=...` if your production backend URL differs:

```bash
cd frontend
flutter build appbundle --release
```

Output bundle: `frontend/build/app/outputs/bundle/release/app-release.aab`.

## 4. Verify signing

```bash
jarsigner -verify -verbose -certs frontend/build/app/outputs/bundle/release/app-release.aab | tail -20
```

## 5. Publish Privacy Policy & Account Deletion on GitHub Pages

1. Replace `ИМЯ_РАЗРАБОТЧИКА` and `ВАШ_EMAIL` in `docs/privacy.html` and `docs/delete-account.html` with your real developer name and support email, then commit and push to `main`:
   ```bash
   sed -i '' 's/ИМЯ_РАЗРАБОТЧИКА/Your Name/g; s/ВАШ_EMAIL/support@yourdomain.com/g' docs/privacy.html docs/delete-account.html
   ```
2. In GitHub repository settings: **Settings → Pages → Source: Deploy from a branch → Branch: `main`, Folder: `/docs` → Save**.
3. Verify both public HTTPS URLs open in a browser:
   - `https://<github-username>.github.io/runcoach-ai/privacy.html`
   - `https://<github-username>.github.io/runcoach-ai/delete-account.html`

## 6. Upload to Google Play Console

1. Create/open the app in Google Play Console (`applicationId`: `com.runcoach.ai`).
2. Under **App content**, enter:
   - **Privacy Policy URL**: `https://<github-username>.github.io/runcoach-ai/privacy.html`
   - **Account Deletion URL**: `https://<github-username>.github.io/runcoach-ai/delete-account.html`
3. Complete **Data Safety**: declare account info (email, name), health/fitness activity (runs, heart rate, sleep), optional location (precise for GPS tracking, approximate for weather), and data shared with OpenRouter (AI coaching) & Open-Meteo (weather).
4. Upload `frontend/build/app/outputs/bundle/release/app-release.aab` to Internal/Closed Testing or Production and submit for review.
