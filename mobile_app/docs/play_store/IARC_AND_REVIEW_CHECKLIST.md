# IARC Age Rating, Health Declaration & Review Checklist — IASO Med

## 1. IARC Age Rating Questionnaire Guidance
When filling out **App content -> Content rating (IARC)** in Google Play Console:
- **Category**: `Reference, News, or Educational` or `Utility, Productivity, Communication, or Other` (select Medical/Health informational utility if prompted).
- **Violence / Fear / Sexual Content / Nudity / Profanity / Gambling / Controlled Substances**: `No` for all items.
- **User Interaction / Communication**:
  - Does the app allow users to interact or exchange content with other users? `Yes` — patients can book appointments and share reports/messages with verified doctors registered on IASO Med.
  - Does the app contain unmoderated public social feeds or open user-to-user chatrooms? `No` (strictly patient-to-doctor clinical workflow protected by RLS).
- **Target Audience & Content**:
  - Recommended Target Age Group in Play Console: **18 and over** (or **13+** with parental/guardian supervision for minors), so Google Play does not apply Families / Designed for Children restrictions to medical record management.
  - Appeal to children? `No`.

---

## 2. Google Play Health Apps Declaration Notes
In **App content -> Health Apps**:
- **Declared features**:
  - `Clinical decision support / Medical reference and education` (plain-language lab report explanations and general health literacy Q&A) — **mark clearly as informational/educational only, non-diagnostic**.
  - `Healthcare services and management` (appointment scheduling and patient-to-doctor report sharing).
- **Features NOT claimed**:
  - Do **NOT** claim diagnosis, treatment, cure, prescription issuance, or regulated medical device (SaMD) status.
- **Mandatory in-app & listing disclaimer**:
  > *"Educational & informational tool only — not a medical diagnosis. Always consult a licensed doctor for medical decisions or emergencies."*
- **Where disclaimer appears in the app**:
  - Auth Screen (`auth_screen.dart`)
  - Patient Home (`patient_home_tab.dart`)
  - Report Upload Sheet (`report_upload_sheet.dart`) & Report Analysis Screen (`reports_tab.dart`)
  - AI Health Chat (`ai_chat_tab.dart`)
  - Profile & Security Sheet (`profile_tab.dart`)

---

## 3. Play Store Build & Permission Removal Verification (`PLAY_STORE_BUILD=true`)
Google Play rejects health/medical apps that declare `REQUEST_INSTALL_PACKAGES` or unnecessary `READ_MEDIA_*` broad storage permissions.

- **Build command** (used in `.github/workflows/build-aab.yml`):
  ```bash
  flutter build appbundle --release \
    --dart-define=PLAY_STORE_BUILD=true \
    --dart-define=SUPABASE_URL=... \
    --dart-define=SUPABASE_ANON_KEY=... \
    --dart-define=API_BASE_URL=https://iaso-med.vercel.app
  ```
- **What `PLAY_STORE_BUILD=true` enforces**:
  1. `mobile_app/android/app/build.gradle.kts` switches the release manifest overlay to `src/playstore/AndroidManifest.xml`, removing:
     - `android.permission.REQUEST_INSTALL_PACKAGES`
     - `android.permission.READ_MEDIA_IMAGES`
     - `android.permission.READ_MEDIA_VIDEO`
     - `android.permission.READ_MEDIA_AUDIO`
  2. `AppUpdater` (`lib/core/updater.dart`), `AppShell` (`lib/main.dart`), `ProfileSheet` (`lib/features/shared/profile_tab.dart`), and `UpdatesTab` (`lib/features/shared/updates_tab.dart`) disable GitHub APK update checks, banners, and `OpenFilex` installation paths.
  3. `.github/workflows/build-aab.yml` asserts that the Gradle merged manifest contains **none** of `REQUEST_INSTALL_PACKAGES` or `READ_MEDIA_*` and verifies `.aab` signing against `release.keystore`.
- **Remaining declared permissions**: `INTERNET`, `CAMERA` (runtime-requested only on Camera scan), `USE_BIOMETRIC` (optional local lock), `POST_NOTIFICATIONS` (optional Android 13+ alerts).
- **16 KB page size & SDKs**: `compileSdk = 36`, `targetSdk = 36`, `minSdk = 24`, AGP `9.3.1`, NDK `28.2.13676358`, and all bundled plugins checked compatible.

---

## 4. Reviewer Test Credentials & Pre-Submission Checklist (Need from User)
Google Play reviewers test authentication, core flows, and account deletion on a live build. **Complete these items before clicking "Send for review" in Play Console:**

- [ ] **Provide Live Demo Patient Credentials in Play Console -> App Access**:
  - Create or designate a non-expired demo patient account (email + password) with **Pattern Lock disabled** (or include the exact 4+ node test pattern if testing lock).
  - Pre-seed 1–2 sample non-PII lab reports so reviewers immediately see biomarker chips and analysis cards.
- [ ] **Provide Live Demo Doctor Credentials in Play Console -> App Access**:
  - Create or designate a verified demo doctor account (email + password) so reviewers can verify the Doctor Home & Shared Reports tabs.
- [ ] **Verify Live Supabase `delete_own_account()` RPC**:
  - Confirm `migration_v5.sql` (`public.delete_own_account()`) has been executed on live Supabase project `dfwmhnwhepwtrbfrfdje` so in-app **Profile & Security -> Delete Account** succeeds during review.
  - Note: If a reviewer deletes the demo account, ensure you recreate it or provide a note/secondary test account.
- [ ] **Decide on Public Web `/delete-account` URL**:
  - Currently `https://iaso-med.vercel.app/privacy` is live (`HTTP 200`) and lists `privacy@iasomed.com`, while account deletion in web (`AccountControlsCard.tsx`) is behind login (`/patient/profile`).
  - Confirm whether to add a dedicated public `/delete-account` page on `https://iaso-med.vercel.app` (requires separate approval since website edits are outside mobile-only scope).
- [ ] **Capture 2–8 Live Phone Screenshots**:
  - Follow `mobile_app/store_assets/screenshots/README.md` to capture screenshots on a phone/emulator and upload them to Play Console.
- [ ] **Play Console Administrative Steps (Out of Code Scope)**:
  - Complete `$25` developer registration, Government ID verification, Play App Signing enrollment, and 12-tester / 14-day closed testing track if required for new personal developer accounts.
