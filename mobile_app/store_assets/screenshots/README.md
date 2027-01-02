# IASO Med Play Store Screenshots Guide

Status: **Still Pending (Need from user)**  
Google Play Console requires **2 to 8 phone screenshots** captured from the live app before submitting the store listing.

## Google Play Requirements
- **Count**: Minimum 2, maximum 8 phone screenshots
- **Format**: PNG or 24-bit JPEG (no alpha channel issues; standard phone `screencap` PNG works directly)
- **Aspect ratio**: 9:16 (portrait) or 16:9 (landscape), with shortest side at least `320 px` and longest side at most `3840 px` (typical `1080x2400` or `1080x1920` phone screen is ideal)
- **Privacy rule**: Use synthetic/demo patient and doctor accounts only. Never upload real patient names, phone numbers, emails, or real diagnostic reports.

## Recommended 5 Screenshots to Capture
Save the captured files in this folder (`mobile_app/store_assets/screenshots/`):

1. `01_patient_home.png` — **Patient Home**: Shows the clinical teal header, summary cards (Reports, Flagged, Upcoming Visits), recent reports, and the medical disclaimer footer.
2. `02_report_upload_ai_analysis.png` — **Report Upload & AI Analysis**: Shows `ReportAnalysisScreen` with extracted biomarkers, severity chips (`Normal`, `Warning`), plain-language summary, and disclaimer.
3. `03_ai_health_chat.png` — **AI Health Chat**: Shows `AiChatTab` with language selector (`English`, `Teluglish`, `Telugu`, `Hindi`), quick prompt chips, and a sample Q&A reply.
4. `04_doctor_booking.png` — **Doctor Booking**: Shows `DoctorsTab` listing verified specialists and the appointment booking sheet.
5. `05_doctor_dashboard.png` — **Doctor Dashboard**: Shows `DoctorHomeTab` with appointment counts, `Accept` / `Complete` actions, and shared report review access.

## Exact `adb` Commands to Capture Screenshots
1. Build and install the Play Store variant on a connected Android phone or emulator (`USB Debugging` enabled):
   ```powershell
   cd mobile_app
   flutter run --release `
     --dart-define=PLAY_STORE_BUILD=true `
     --dart-define=SUPABASE_URL=<YOUR_SUPABASE_URL> `
     --dart-define=SUPABASE_ANON_KEY=<YOUR_SUPABASE_ANON_KEY> `
     --dart-define=API_BASE_URL=https://iaso-med.vercel.app
   ```
2. Verify your device is connected:
   ```powershell
   adb devices
   ```
3. Navigate to each screen on the phone/emulator and run `adb exec-out screencap -p`:
   ```powershell
   cd mobile_app\store_assets\screenshots
   adb exec-out screencap -p > 01_patient_home.png
   # Navigate to Report Analysis screen, then run:
   adb exec-out screencap -p > 02_report_upload_ai_analysis.png
   # Navigate to AI Chat tab, then run:
   adb exec-out screencap -p > 03_ai_health_chat.png
   # Navigate to Doctors tab, then run:
   adb exec-out screencap -p > 04_doctor_booking.png
   # Sign in with Demo Doctor account and navigate to Doctor Home, then run:
   adb exec-out screencap -p > 05_doctor_dashboard.png
   ```
4. Open each PNG to confirm no personal data, test errors, or debug banners appear before uploading to Play Console.
