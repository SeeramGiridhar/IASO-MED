# IASO Med Mobile App — Changelog & Release Documentation

Read-only release history mirrored inside the app (**Profile & Security → Release Notes & Changes**). Updated on every release so users can review every new feature, modification, fix, and compatibility update.

---

## v1.2.0 (2027-01-03 — Pending Tag)
**Android Compatibility, Play Store Readiness, Share App & Release Notes**

### New Features
- **Share IASO Med** inside Profile using Android's native `Intent.ACTION_SEND` share sheet (with clipboard fallback). Automatically shares the Play Store link when `PLAY_STORE_BUILD=true` or the GitHub Releases link for direct APK builds.
- **Read-only Release Notes & Changes** screen inside Profile documenting every release offline across both APK and Play Store builds.
- **In-app Delete Account** flow in Profile with explicit `DELETE` confirmation dialog (wired to `delete_own_account` RPC).
- **Medical Disclaimer banners** (`MedicalDisclaimerBanner`) across Auth, Patient Home, Report Analysis, Report Upload, AI Chat, and Profile screens.

### Compatibility & Reliability
- Real device ABI detection (`Build.SUPPORTED_ABIS`) via `MethodChannel('com.iasomed.mobile/platform')` so `armeabi-v7a`, `arm64-v8a`, and `x86_64` phones pick the exact matching split APK and SHA-256 checksum.
- Case-insensitive SHA-256 matching in `parseExpectedSha256`.
- Small-screen (`320×568` / `360×640`) and Large font (`1.5x–1.8x`) `RenderFlex` overflow fixes across shell, home tabs, reports tabs, doctors, AI chat, auth, pattern lock, updates, and profile sheets.
- Friendly Android 13–17 permission denial handling for notifications, camera, photos, and PDF picker.

### Play Store Readiness
- `PLAY_STORE_BUILD=true` disables GitHub self-updater / `OpenFilex`, hides the App Updates tile, switches `UpdatesTab` to a Play Store notice, and strips `REQUEST_INSTALL_PACKAGES` and `READ_MEDIA_*` permissions (`src/playstore/AndroidManifest.xml`).
- Added `.github/workflows/build-aab.yml`, Play Store listing copy, Data Safety answers, IARC & review checklist, `512×512` icon, and `1024×500` feature graphic.
- Verified 16 KB page-size baseline (AGP `9.3.1`, Gradle `9.5.0`, Flutter `3.50.3`, `compileSdk`/`targetSdk 36`).

---

## v1.1.1 (2027-01-03)
**3x Smaller Split APKs & Faster, Corruption-Resistant Updates**
- Switched CI builds to `--split-per-abi`: `arm64-v8a` dropped from `54.74 MB` → `19.73 MB` (`armeabi-v7a`: `17.62 MB`, `x86_64`: `20.97 MB`).
- Non-blocking notification progress updates throttled to `700 ms` inside the download stream.
- Rolling 2-second window speed estimator (`KB/s` / `MB/s`).
- Automatic download retry (up to 2 retries) on network or SHA-256 failure.
- Per-APK `apksigner` cert checks and per-asset SHA-256 checksums published in release notes.

---

## v1.1.0 (2027-01-02)
**Calm Clinical Teal UI, 4-Tab Shell, Hero Dashboards & Smart AI Cache**
- Calm Clinical Teal theme (Light + Dark: `#0D9488` primary, `#0EA5E9` sky accent).
- Cleaner 4-tab bottom navigation (`Home`, `Reports`/`Review`, `AI Chat`, `Doctors`/`Schedule`) with AppBar role pill and Profile update badge dot.
- Gradient hero dashboards, time-based greetings, tappable stat cards (`Flagged`/`Pending` amber highlights), and colored status pills.
- Multi-layer AI chat cache (`L1` RAM LRU → `L2` local disk JSON → `L3` Supabase `ai_cache`) with SHA-256 prompt keys, English/Teluglish topic reuse, urgent-symptom bypass, and 1-tap `Ask AI fresh`.
- API timeouts (`25s`/`45s`), safe non-JSON error handling, `IasoApiClient.shared` HTTP keep-alive reuse, and parallel doctor report queries (`Future.wait`).
- Applied idempotent Supabase migration on `public.ai_cache` (`preferred_language`, `prompt_preview`, `expires_at`, index, and RLS).

---

## v1.0.9 (2026-12-31)
- Switched CI APK signature verification from legacy `keytool -jarfile` to `apksigner` for v2/v3 certificate SHA-256 checks.

## v1.0.8 (2026-12-31)
- Resolved Supabase RLS chat and storage bugs, added 3.0 MB base64 analyze guard, and initialized FCM notification channel.

## v1.0.7 (2026-12-31)
- Upgraded CI JDK to 21 for AGP 9.3 lint compatibility and prevented plugin `lintVital` crashes.

## v1.0.6 (2026-12-31)
- Forced library subprojects to `compileSdk >= 36` and set `minSdk >= 24` (Android 7.0+).

## v1.0.5 (2026-12-31)
- Committed real Android foundation (`FlutterFragmentActivity`, core library desugaring, OAuth `https` queries, `--build-name` parity).

## v1.0.4 (2026-12-31)
- Enabled Java core library desugaring for `flutter_local_notifications`.

## v1.0.3 (2026-12-31)
- Stripped trailing newlines from Supabase secrets in `--dart-define`.

## v1.0.2 (2026-12-31)
- Matched CI Flutter version to `3.50.3` and removed default `widget_test.dart`.

## v1.0.1 (2026-12-31)
- Initial signed Android release with Patient & Doctor modes, AI Health Chat (EN, Teluglish, Telugu, Hindi), Reports upload queue, 3×3 pattern + biometric lock, FCM notifications, hardened `/api/analyze` JWT auth, and in-app updates.
