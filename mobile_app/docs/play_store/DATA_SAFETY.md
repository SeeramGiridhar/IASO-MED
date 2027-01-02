# Google Play Data Safety Form Guide — IASO Med

This mapping is derived directly from IASO Med's Android codebase (`AuthService`, `ReportUploadQueue`, `IasoApiClient`, `AiChatTab`, `AiChatCache`, `PushService`) and `https://iaso-med.vercel.app/privacy`.

---

## 1. Overview Questions in Play Console
- **Does your app collect or share any of the required user data types?** `Yes`
- **Is all of the user data collected by your app encrypted in transit?** `Yes`
  - `AndroidManifest.xml` sets `android:usesCleartextTraffic="false"`.
  - All traffic to Supabase (`https://dfwmhnwhepwtrbfrfdje.supabase.co`), Vercel API (`https://iaso-med.vercel.app/api/*`), and FCM uses HTTPS/TLS.
- **Which of the following methods of creating an account does your app support?**
  - Email and password (`AuthService.signInWithEmail` / `signUpWithEmail`)
  - OAuth (`AuthService.signInWithGoogle` via `iasomed://auth-callback`)
- **Do you provide a way for users to request that their data is deleted?** `Yes`
  - **In-app deletion**: Available inside Profile & Security (`ProfileSheet` -> `Delete Account` -> calls `AuthService.deleteOwnAccount()` -> storage cleanup + `delete_own_account()` RPC + local cache wipe + sign-out).
  - **Privacy / deletion contact**: `https://iaso-med.vercel.app/privacy` (`privacy@iasomed.com`).
  - **Note to verify before submission**: Confirm `migration_v5.sql` (`public.delete_own_account()`) is applied on live Supabase (`dfwmhnwhepwtrbfrfdje`), and decide whether to add a dedicated public `/delete-account` web page for Play Console's "Delete account URL" field.

---

## 2. Data Types Collected & Purposes

| Play Console Category | Data Type | Collected | Shared | Ephemeral? | Required or Optional | Purpose | Code / Backend Source |
|---|---|---|---|---|---|---|---|
| **Personal info** | Name | Yes | With user-chosen doctors | No | Required (Sign up) | App functionality, Account management | `public.profiles.full_name`, Supabase Auth metadata |
| **Personal info** | Email address | Yes | No | No | Required (Auth) | App functionality, Account management | Supabase Auth (`auth.users.email`) |
| **Personal info** | User IDs | Yes | No | No | Required (Auth) | App functionality, Account management | Supabase UUID (`auth.uid()`) |
| **Health and fitness** | Health info (Lab reports, PDFs, images, extracted biomarkers, clinical notes, AI chat health questions) | Yes | Yes — **only** when patient explicitly shares a report or books an appointment with a doctor | No | Optional (user-initiated upload/chat) | App functionality (report storage, plain-language AI analysis via `/api/analyze` and `/api/chat`, doctor review) | `medical-reports` Supabase Storage bucket, `public.reports`, `public.appointments`, `/api/analyze`, `/api/chat`, `AiChatCache` |
| **Files and docs** | Files and docs (User-picked medical PDFs and report photos) | Yes | With user-chosen doctors | No | Optional (user-initiated) | App functionality | `ReportUploadSheet`, `ReportUploadQueue` |
| **Messages** | Other in-app messages (Patient-doctor consultation messages / appointment notes) | Yes | With consulting doctor/patient | No | Optional | App functionality | `public.appointments`, `public.conversations`, `public.messages` |
| **Device or other IDs** | Device or other IDs (Firebase Cloud Messaging token) | Conditional (if `google-services.json` is present & notification permission granted) | No | No | Optional | App functionality (appointment & report notifications) | `PushService.getToken()` |

---

## 3. Data Types NOT Collected / NOT Used
- **Location** (Precise or Approximate): Not collected (`No`)
- **Financial info** (Credit cards, payment history): Not collected in mobile app (`No`)
- **Contacts / Calendar / Call logs / SMS**: Not collected (`No`)
- **Web browsing / App activity for ads**: Not collected (`No`)
- **Advertising / Marketing / Data Brokers**: **Zero** ads, **zero** analytics/tracking SDKs, and **zero** selling of health data.

---

## 4. Handling & Storage Security Notes
- **Authentication**: Supabase JWT Bearer tokens required on `/api/analyze` and `/api/chat` (`api/_auth.js`). No Gemini API key is shipped in the mobile binary.
- **Database Access**: PostgreSQL Row-Level Security (RLS) restricts `reports`, `appointments`, and `profiles` to the owning patient or explicitly authorized doctor.
- **Local Cache**: `AiChatCache` (`ai_chat_cache.json`) stores non-urgent general health Q&A locally in app support storage and is deleted when the user signs out via `deleteOwnAccount()`. Urgent symptom prompts bypass caching (`isUrgentSymptomPrompt`).
- **Play Store Build**: Compiled with `--dart-define=PLAY_STORE_BUILD=true`, which removes `AppUpdater` / GitHub APK downloads and strips `REQUEST_INSTALL_PACKAGES` and `READ_MEDIA_*` permissions from the merged Android manifest.
