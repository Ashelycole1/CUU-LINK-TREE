/**
 * The public address people share, e.g. "eventlink.ashelycole.dev".
 * Set VITE_PUBLIC_URL to change it. It is only used for labels and prefixes,
 * so "localhost:5173" never shows in the UI during development; links still
 * open on the current origin.
 */
const configured = (import.meta.env.VITE_PUBLIC_URL as string | undefined)?.trim();
export const PUBLIC_HOST = (configured || "https://eventlink.ashelycole.dev").replace(/^https?:\/\//, "").replace(/\/+$/, "");

/**
 * Where the Android preview APK downloads from. CI's `android-preview` job
 * (.github/workflows/mobile-flutter.yml) rebuilds it on every push to main
 * and replaces the file on the `android-preview` GitHub release, so this
 * link always serves the newest build. Set VITE_ANDROID_APK_URL to host it
 * somewhere else.
 */
const apkConfigured = (import.meta.env.VITE_ANDROID_APK_URL as string | undefined)?.trim();
export const ANDROID_APK_URL =
  apkConfigured || "https://github.com/Ashelycole1/CUU-LINK-TREE/releases/download/android-preview/event-tree.apk";
