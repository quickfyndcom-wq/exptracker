# Mobile app downloads

`fintrack.apk` is the Android release (arm64-v8a) served at:

```text
/downloads/fintrack.apk
```

Rebuild and refresh:

```bash
flutter build apk --release --split-per-abi
cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk saas/public/downloads/fintrack.apk
```

Optional env overrides:

```bash
NEXT_PUBLIC_ANDROID_APK_URL=/downloads/fintrack.apk
NEXT_PUBLIC_ANDROID_APP_URL=https://play.google.com/store/apps/details?id=...
NEXT_PUBLIC_IOS_APP_URL=https://apps.apple.com/app/id...
```
