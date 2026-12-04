/** Public store / APK links for the marketing site. */

export function androidAppUrl() {
  return (
    process.env.NEXT_PUBLIC_ANDROID_APP_URL?.trim() ||
    process.env.NEXT_PUBLIC_ANDROID_APK_URL?.trim() ||
    "/downloads/fintrack.apk"
  );
}

export function iosAppUrl() {
  return process.env.NEXT_PUBLIC_IOS_APP_URL?.trim() || "";
}

export function hasIosApp() {
  return Boolean(iosAppUrl());
}
