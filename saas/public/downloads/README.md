# Mobile app downloads

Put the Android release APK here as:

```text
fintrack.apk
```

The landing page “Get it on Android” button links to `/downloads/fintrack.apk` by default.

Optional env overrides (SaaS `.env`):

```bash
NEXT_PUBLIC_ANDROID_APK_URL=/downloads/fintrack.apk
NEXT_PUBLIC_ANDROID_APP_URL=https://play.google.com/store/apps/details?id=...
NEXT_PUBLIC_IOS_APP_URL=https://apps.apple.com/app/id...
```

Build an APK from the Flutter project:

```bash
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk saas/public/downloads/fintrack.apk
```
