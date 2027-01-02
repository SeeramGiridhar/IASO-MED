/// Read-only release notes entry displayed inside Profile -> Release Notes.
class ReleaseNoteSection {
  final String title;
  final List<String> items;

  const ReleaseNoteSection({
    required this.title,
    required this.items,
  });
}

class ReleaseNoteEntry {
  final String version;
  final String date;
  final String headline;
  final bool isUpcoming;
  final List<ReleaseNoteSection> sections;

  const ReleaseNoteEntry({
    required this.version,
    required this.date,
    required this.headline,
    this.isUpcoming = false,
    required this.sections,
  });
}

/// Verified chronological release history (newest first), matching `mobile_app/docs/CHANGELOG.md`.
/// Read-only inside the app for both GitHub APK and Play Store builds.
const List<ReleaseNoteEntry> kAppReleaseNotes = [
  ReleaseNoteEntry(
    version: 'v1.2.0',
    date: '2027-01-03',
    headline: 'Android Compatibility, Play Store Readiness, Share App & Release Notes',
    isUpcoming: true,
    sections: [
      ReleaseNoteSection(
        title: 'New Features',
        items: [
          'Built-in Share IASO Med option in Profile (uses native Android share sheet with clipboard fallback; shares Play Store link on store builds or GitHub Releases link on APK builds).',
          'Read-only Release Notes & Changes screen inside Profile so every past and future update is documented inside the app.',
          'In-app Delete Account flow in Profile with explicit DELETE confirmation dialog (wired to delete_own_account RPC).',
          'Clear educational/informational medical disclaimer banners across Auth, Home, Reports, Report Upload, AI Chat, and Profile screens.',
        ],
      ),
      ReleaseNoteSection(
        title: 'Compatibility & Reliability',
        items: [
          'Real device ABI detection (Build.SUPPORTED_ABIS) in the in-app updater so 32-bit armeabi-v7a, arm64-v8a, and x86_64 phones automatically select the exact matching APK and SHA-256 checksum.',
          'Case-insensitive SHA-256 checksum matching when parsing release notes.',
          'Small-screen (320×568 / 360×640) and Large system font (1.5x–1.8x) overflow fixes across main shell, tabs, auth, pattern lock, chat, and profile sheets.',
          'Friendly Android 13–17 permission denial handling for notifications, camera, photos, and PDF picker without crashing.',
        ],
      ),
      ReleaseNoteSection(
        title: 'Play Store Readiness',
        items: [
          'PLAY_STORE_BUILD=true flag disables self-updating APK downloads and strips REQUEST_INSTALL_PACKAGES and READ_MEDIA_* permissions in the Play Store manifest.',
          'Added Android App Bundle (.aab) release workflow (.github/workflows/build-aab.yml), store listing docs, Data Safety answers, IARC checklist, 512×512 icon, and 1024×500 feature graphic.',
          'Verified 16 KB page-size baseline (AGP 9.3.1, Gradle 9.5.0, Flutter 3.50.3, compileSdk/targetSdk 36).',
        ],
      ),
    ],
  ),
  ReleaseNoteEntry(
    version: 'v1.1.1',
    date: '2027-01-03',
    headline: '3x Smaller Split APKs & Faster, Corruption-Resistant Updates',
    sections: [
      ReleaseNoteSection(
        title: 'Performance & Reliability',
        items: [
          'Switched release APKs to --split-per-abi: arm64-v8a dropped from 54.74 MB to 19.73 MB (armeabi-v7a: 17.62 MB, x86_64: 20.97 MB).',
          'Removed blocking await from download notification progress updates and throttled updates to 700 ms so network reads never stall.',
          'Added rolling 2-second download speed calculation for accurate live KB/s and MB/s display.',
          'Added automatic retry (up to 2 retries) when a download fails or fails SHA-256 verification.',
          'Added per-APK apksigner certificate checks and per-asset SHA-256 checksums in release notes.',
        ],
      ),
    ],
  ),
  ReleaseNoteEntry(
    version: 'v1.1.0',
    date: '2027-01-02',
    headline: 'Calm Clinical Teal UI, 4-Tab Shell, Hero Dashboards & Smart AI Cache',
    sections: [
      ReleaseNoteSection(
        title: 'UI & UX',
        items: [
          'Refreshed Light and Dark themes to Calm Clinical Teal (#0D9488 primary, #0EA5E9 sky accent).',
          'Simplified bottom navigation to 4 core tabs (Home, Reports/Review, AI Chat, Doctors/Schedule) with an AppBar role pill and update dot on Profile.',
          'Upgraded Patient and Doctor Home screens with teal gradient hero cards, time-based greetings, tappable stat cards (amber highlights for Flagged/Pending), and colored status pills.',
        ],
      ),
      ReleaseNoteSection(
        title: 'Performance & AI Caching',
        items: [
          'Added L1 (RAM LRU) → L2 (local JSON disk) → L3 (Supabase ai_cache) multi-layer caching with SHA-256 prompt keys and English/Teluglish smart topic reuse.',
          'Added urgent-symptom cache bypass and a 1-tap Ask AI fresh button on topic-matched replies.',
          'Added 25s chat / 45s analyze timeouts, safe non-JSON 502/503/504 error handling, shared HTTP keep-alive client reuse, and parallel doctor report loading.',
        ],
      ),
      ReleaseNoteSection(
        title: 'Database & Tests',
        items: [
          'Applied idempotent Supabase migration on public.ai_cache (preferred_language, prompt_preview, expires_at, index, and authenticated RLS policies).',
          'Added unit test coverage for IasoApiClient and AiChatCache (35/35 passing at release).',
        ],
      ),
    ],
  ),
  ReleaseNoteEntry(
    version: 'v1.0.9',
    date: '2026-12-31',
    headline: 'apksigner v2/v3 Verification for Release APKs',
    sections: [
      ReleaseNoteSection(
        title: 'Fixes & Security',
        items: [
          'Switched CI APK signature verification from legacy keytool -jarfile to apksigner for accurate v2/v3 certificate SHA-256 checks.',
        ],
      ),
    ],
  ),
  ReleaseNoteEntry(
    version: 'v1.0.8',
    date: '2026-12-31',
    headline: 'RLS Chat/Storage Fixes, 3 MB Analyze Guard & FCM Channel Init',
    sections: [
      ReleaseNoteSection(
        title: 'Fixes & Security',
        items: [
          'Resolved Supabase RLS chat and storage bugs.',
          'Added 3.0 MB base64 guard to stay safely within Vercel analyze payload limits.',
          'Initialized Firebase Cloud Messaging notification channel properly on Android.',
        ],
      ),
    ],
  ),
  ReleaseNoteEntry(
    version: 'v1.0.7',
    date: '2026-12-31',
    headline: 'CI Upgrade to JDK 21 & AGP 9.3 Build Fixes',
    sections: [
      ReleaseNoteSection(
        title: 'Build & Compatibility',
        items: [
          'Upgraded CI JDK to 21 for AGP 9.3 lint compatibility and prevented plugin lintVital build crashes.',
        ],
      ),
    ],
  ),
  ReleaseNoteEntry(
    version: 'v1.0.6',
    date: '2026-12-31',
    headline: 'compileSdk 36 Compatibility & minSdk 24 Baseline',
    sections: [
      ReleaseNoteSection(
        title: 'Build & Compatibility',
        items: [
          'Configured library subprojects to compileSdk >= 36 and set minSdk >= 24 (Android 7.0+).',
        ],
      ),
    ],
  ),
  ReleaseNoteEntry(
    version: 'v1.0.5',
    date: '2026-12-31',
    headline: 'Persistent Android Foundation for In-Place Updates',
    sections: [
      ReleaseNoteSection(
        title: 'Build & Compatibility',
        items: [
          'Committed dedicated Android project setup with FlutterFragmentActivity, core library desugaring, OAuth https queries, and --build-name parity.',
        ],
      ),
    ],
  ),
  ReleaseNoteEntry(
    version: 'v1.0.4',
    date: '2026-12-31',
    headline: 'Core Library Desugaring Enabled',
    sections: [
      ReleaseNoteSection(
        title: 'Fixes',
        items: [
          'Enabled Java core library desugaring required by flutter_local_notifications.',
        ],
      ),
    ],
  ),
  ReleaseNoteEntry(
    version: 'v1.0.3',
    date: '2026-12-31',
    headline: 'CI Secret Whitespace Sanitization',
    sections: [
      ReleaseNoteSection(
        title: 'Fixes',
        items: [
          'Stripped trailing newlines from Supabase secrets passed into --dart-define during CI builds.',
        ],
      ),
    ],
  ),
  ReleaseNoteEntry(
    version: 'v1.0.2',
    date: '2026-12-31',
    headline: 'CI Flutter Version Alignment',
    sections: [
      ReleaseNoteSection(
        title: 'Build',
        items: [
          'Matched CI Flutter version to 3.50.3 and removed default generated widget_test.dart.',
        ],
      ),
    ],
  ),
  ReleaseNoteEntry(
    version: 'v1.0.1',
    date: '2026-12-31',
    headline: 'Initial Signed Android Release of IASO Med',
    sections: [
      ReleaseNoteSection(
        title: 'Initial Launch',
        items: [
          'Patient & Doctor modes with separate tabs for Home, Reports, AI Health Chat (EN, Teluglish, Telugu, Hindi), Doctors/Schedule, and App Updates.',
          'Supabase Auth, 3×3 pattern lock, biometric unlock, upload queue, and Firebase push notifications.',
          'Hardened /api/analyze JWT authentication and persistent signing for future in-place updates.',
        ],
      ),
    ],
  ),
];
