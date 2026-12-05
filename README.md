# LabFlow Laboratory Management Application

This folder contains the Flutter client, Go API, and project documentation.

## Open the project in VS Code

1. In VS Code, choose **File → Open Folder…**.
2. Select the project root folder containing `README.md`, `frontend`, `backend`, and `docs`.
3. If VS Code asks whether you trust the folder, choose the option that matches your own project files.

You can also open Terminal, move into the extracted folder, and run `code .` if the VS Code command is installed.

## Start the backend

1. Copy `backend/.env.example` to `backend/.env`.
2. Fill in `MONGODB_URI`, `MONGODB_DATABASE`, and a strong `JWT_SECRET`.
3. For staff invitations and password resets, configure `GMAIL_OAUTH_CLIENT_ID`, `GMAIL_OAUTH_CLIENT_SECRET`, `GMAIL_REFRESH_TOKEN`, and `GMAIL_FROM`. These are separate from `GOOGLE_CLIENT_ID`, which is used to verify Google sign-in tokens. The Gmail OAuth client must have the `https://www.googleapis.com/auth/gmail.send` scope, and the From address must be the authorized Gmail account or one of its verified send-as aliases. Keep these secrets in `.env` or the hosting provider's secret settings; never commit them.
4. Set `STAFF_ACTIVATION_URL` to the browser URL used in Staff invitation links (for local testing, `http://localhost:7357`). Keep `FRONTEND_URL` for the existing app destination. Set `CORS_ALLOWED_ORIGINS` to the browser origin(s); for the local command below use `http://localhost:7357,http://127.0.0.1:7357`.
5. In a VS Code terminal, run:

   ```sh
   cd backend
   go run .
   ```

The API listens on `http://localhost:8080` by default.

When the OAuth consent screen is in Testing mode, only listed test users can authorize it, and Google may expire the refresh token after seven days. Reauthorize if email sending later reports an invalid or expired refresh token.

## Start the Flutter app in a browser

In a second VS Code terminal, run:

```sh
cd frontend
flutter pub get
flutter run -d chrome --web-hostname localhost --web-port 7357 --dart-define=API_BASE_URL=http://localhost:8080/api
```

For Google sign-in in a browser, add `--dart-define=GOOGLE_WEB_CLIENT_ID=...` using the OAuth web client ID, and set the same client ID in `backend/.env` as `GOOGLE_CLIENT_ID`. Email and password login do not require Google configuration.

For Android, use an Android OAuth app client ID as `GOOGLE_NATIVE_CLIENT_ID` when required by your platform setup and set `GOOGLE_SERVER_CLIENT_ID` to the client ID accepted by the backend. The backend's `GOOGLE_CLIENT_ID` must match the audience of the ID token.

## Production URLs and sideloadable Android APK

The deployed Firebase web build was checked and contains the Render API URL, `https://lab-man-app.onrender.com/api`. Release Flutter builds now default to that HTTPS API URL when `API_BASE_URL` is omitted; debug builds continue to use the local development URL. The Android main manifest includes the Internet permission required by release APKs.

To build and deploy an updated web frontend:

```sh
cd frontend
flutter build web --release --dart-define=API_BASE_URL=https://lab-man-app.onrender.com/api
firebase deploy --only hosting
```

Before the first release build, create and back up a private release keystore. For example, run `keytool -genkeypair -v -keystore "$HOME/labflow-release-key.jks" -keyalg RSA -keysize 2048 -validity 10000 -alias labflow`; enter the passwords only at the local prompts. Copy `frontend/android/key.properties.example` to `frontend/android/key.properties` and fill in the local keystore path and passwords. The key properties file and `.jks` files are ignored by Git. Do not send the passwords or keystore to anyone.

The Android application ID is `com.salima.labflow`. If Google sign-in is enabled in the APK, create/update its Android OAuth client for this application ID and the release keystore's SHA-1 fingerprint. Supply that Android OAuth client as `GOOGLE_NATIVE_CLIENT_ID` and the existing backend/web OAuth client as `GOOGLE_SERVER_CLIENT_ID` at build time.

Build one universal APK for sideloading on compatible Android phones with different CPU architectures:

```sh
cd frontend
flutter build apk --release \
  --dart-define=API_BASE_URL=https://lab-man-app.onrender.com/api \
  --dart-define=GOOGLE_NATIVE_CLIENT_ID=YOUR_ANDROID_OAUTH_CLIENT_ID \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=YOUR_WEB_OAUTH_CLIENT_ID
```

The APK is written to `frontend/build/app/outputs/flutter-apk/app-release.apk`. Email/password login does not require the Google client ID build arguments, but Google sign-in does. The Android release build now requires the private signing configuration rather than silently falling back to the debug key. An APK is only installable on compatible Android devices; it cannot be installed on iPhones.

## Profiles

Both roles use the authenticated profile endpoints:

- `GET /api/profile` reads the signed-in user's profile.
- `PATCH /api/profile` updates that user's display name.

The backend gets the user ID from the bearer token. Email and role are displayed as read-only fields.
