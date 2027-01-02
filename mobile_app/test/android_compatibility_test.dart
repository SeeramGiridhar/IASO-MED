import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iaso_med_mobile/core/ai_chat_cache.dart';
import 'package:iaso_med_mobile/core/api_client.dart';
import 'package:iaso_med_mobile/core/config.dart';
import 'package:iaso_med_mobile/core/updater.dart';
import 'package:iaso_med_mobile/core/upload_queue.dart';
import 'package:iaso_med_mobile/features/auth/auth_screen.dart';
import 'package:iaso_med_mobile/features/auth/auth_service.dart';
import 'package:iaso_med_mobile/features/auth/pattern_lock_screen.dart';
import 'package:iaso_med_mobile/features/doctor/doctor_home_tab.dart';
import 'package:iaso_med_mobile/features/patient/ai_chat_tab.dart';
import 'package:iaso_med_mobile/features/patient/doctors_tab.dart';
import 'package:iaso_med_mobile/features/patient/patient_home_tab.dart';
import 'package:iaso_med_mobile/features/patient/patient_models.dart';
import 'package:iaso_med_mobile/features/patient/report_upload_sheet.dart';
import 'package:iaso_med_mobile/features/patient/reports_tab.dart';
import 'package:iaso_med_mobile/features/shared/medical_disclaimer.dart';
import 'package:iaso_med_mobile/features/shared/profile_tab.dart';
import 'package:iaso_med_mobile/features/shared/updates_tab.dart';
import 'package:iaso_med_mobile/main.dart';

Widget _wrapCompactPhone(Widget child, {bool wrapInScaffold = true}) {
  return MaterialApp(
    home: MediaQuery(
      data: const MediaQueryData(
        size: Size(360, 640),
        textScaler: TextScaler.linear(1.5),
      ),
      child: wrapInScaffold ? Scaffold(body: child) : child,
    ),
  );
}

Future<void> _pumpPhoneViewport(
  WidgetTester tester,
  Widget child, {
  bool wrapInScaffold = true,
}) async {
  await tester.binding.setSurfaceSize(const Size(360, 640));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(_wrapCompactPhone(child, wrapInScaffold: wrapInScaffold));
  await tester.pump();
}

void main() {
  group('Small-screen (360x640) & large-font (1.5x) layout compatibility', () {
    testWidgets('AppShell renders Patient and Doctor headers without overflow', (tester) async {
      await _pumpPhoneViewport(
        tester,
        const AppShell(
          userId: null,
          userName: 'Seeram Giridhar',
          userRole: 'patient',
          playStoreBuild: true,
        ),
        wrapInScaffold: false,
      );
      expect(tester.takeException(), isNull);

      await _pumpPhoneViewport(
        tester,
        const AppShell(
          userId: null,
          userName: 'Dr. Sarah Jenkins',
          userRole: 'doctor',
          playStoreBuild: true,
        ),
        wrapInScaffold: false,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('PatientHomeTab renders cleanly without overflow and shows disclaimer', (tester) async {
      await _pumpPhoneViewport(
        tester,
        PatientHomeTab(
          userName: 'Seeram Giridhar',
          userId: null,
          onOpenReports: () {},
          onOpenChat: () {},
          onOpenDoctors: () {},
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Reports'), findsWidgets);

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump();
      expect(find.textContaining('Always consult a licensed doctor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('DoctorHomeTab renders cleanly without overflow', (tester) async {
      await _pumpPhoneViewport(
        tester,
        DoctorHomeTab(
          userName: 'Dr. Sarah Jenkins',
          userId: null,
          onOpenReview: () {},
          onOpenMessages: () {},
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Pending'), findsOneWidget);
    });

    testWidgets('ReportAnalysisScreen handles long biomarkers without overflow', (tester) async {
      const report = MedicalReport(
        id: 'rep-1',
        title: 'Comprehensive Metabolic & Lipid Panel with Extended Differential',
        category: 'Blood Test',
        status: 'warning',
        reportDate: '2027-01-01',
        summary: 'Mildly elevated LDL cholesterol and fasting glucose observed.',
        keyFindings: [
          'HbA1c is slightly above optimal threshold.',
          'Vitamin D level is within acceptable seasonal range.',
        ],
        recommendations: [
          'Follow up with primary physician for repeat fasting lipids in 3 months.',
        ],
        markers: [
          ReportMarker(
            name: 'Hemoglobin A1c (Glycated Hemoglobin Whole Blood HPLC)',
            value: '6.4',
            unit: '% NGSP / mmol/mol',
            range: '4.0 - 5.6 % (non-diabetic)',
            status: 'warning',
          ),
          ReportMarker(
            name: 'Low-Density Lipoprotein Cholesterol (Direct Enzymatic Assay)',
            value: '168',
            unit: 'mg/dL (4.35 mmol/L)',
            range: '< 100 mg/dL optimal',
            status: 'critical',
          ),
        ],
      );

      await _pumpPhoneViewport(
        tester,
        const ReportAnalysisScreen(report: report),
        wrapInScaffold: false,
      );
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pump();
      expect(find.textContaining('Always consult a licensed doctor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AuthScreen renders Sign In and Register without overflow', (tester) async {
      await _pumpPhoneViewport(
        tester,
        AuthScreen(authService: AuthService()),
        wrapInScaffold: false,
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Always consult a licensed doctor'), findsOneWidget);

      final toggleBtn = find.text('New to IASO Med? Create Account');
      await tester.ensureVisible(toggleBtn);
      await tester.tap(toggleBtn);
      await tester.pump();
      expect(find.text('Full Name'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PatternLockScreen renders cleanly at 360x640 with 1.5x text', (tester) async {
      await _pumpPhoneViewport(
        tester,
        PatternLockScreen(
          userName: 'Seeram Giridhar',
          onVerify: (_) async => true,
          onUnlocked: () {},
          onSignOut: () {},
        ),
        wrapInScaffold: false,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Clear'), findsOneWidget);
      expect(find.text('Unlock'), findsOneWidget);
    });

    testWidgets('AiChatTab renders cleanly with compact disclaimer and no overflow', (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('iaso_ai_chat_test_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final cache = AiChatCache(
        diskFileProvider: () async =>
            File('${tempDir.path}${Platform.pathSeparator}ai_chat_cache.json'),
      );
      final api = IasoApiClient(
        baseUrl: 'https://iaso-med.vercel.app',
        client: MockClient((_) async => http.Response('{"text":"ok"}', 200)),
        tokenProvider: () => 'test-token',
      );

      await _pumpPhoneViewport(
        tester,
        AiChatTab(apiClient: api, chatCache: cache),
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Always consult a licensed doctor'), findsOneWidget);
    });

    testWidgets('DoctorsTab renders cleanly without overflow', (tester) async {
      await _pumpPhoneViewport(
        tester,
        const DoctorsTab(userId: null, userRole: 'patient'),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Find Doctors'), findsOneWidget);
      expect(find.text('Messages'), findsOneWidget);
    });

    testWidgets('ReportUploadSheet renders cleanly with compact disclaimer', (tester) async {
      final queue = ReportUploadQueue(userId: 'user-1');
      addTearDown(queue.dispose);

      await _pumpPhoneViewport(
        tester,
        ReportUploadSheet(queue: queue),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Camera'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
      expect(find.text('Multi-PDF'), findsOneWidget);
      expect(find.textContaining('Always consult a licensed doctor'), findsOneWidget);
    });
  });

  group('Play Store build gating & ProfileSheet flows', () {
    testWidgets('UpdatesTab (playStoreBuild: true) shows Google Play notice and no APK buttons', (tester) async {
      await _pumpPhoneViewport(
        tester,
        const UpdatesTab(playStoreBuild: true),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Google Play Updates'), findsOneWidget);
      expect(find.text('Updates are managed automatically by Google Play.'), findsOneWidget);
      expect(find.text('Check Now'), findsNothing);
      expect(find.textContaining('Download & Install'), findsNothing);
      expect(find.text('Update Now'), findsNothing);
    });

    testWidgets('ProfileSheet toggles App Updates based on playStoreBuild and hides Delete for admin', (tester) async {
      await _pumpPhoneViewport(
        tester,
        ProfileSheet(
          name: 'Seeram Giridhar',
          email: 'giridhar@example.com',
          role: 'patient',
          patternEnabled: true,
          playStoreBuild: false,
          onOpenUpdates: () {},
          onLockNow: () {},
          onSignOut: () {},
          onDeleteAccount: () async {},
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('App Updates'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);
      expect(find.text('Delete Account'), findsOneWidget);

      await _pumpPhoneViewport(
        tester,
        ProfileSheet(
          name: 'Play User',
          email: 'play@example.com',
          role: 'patient',
          patternEnabled: false,
          playStoreBuild: true,
          onOpenUpdates: () {},
          onDeleteAccount: () async {},
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('App Updates'), findsNothing);
      expect(find.text('Privacy Policy'), findsOneWidget);
      expect(find.text('Delete Account'), findsOneWidget);

      await _pumpPhoneViewport(
        tester,
        ProfileSheet(
          name: 'Admin User',
          email: 'admin@example.com',
          role: 'admin',
          patternEnabled: false,
          playStoreBuild: true,
          onDeleteAccount: () async {},
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Delete Account'), findsNothing);
    });

    testWidgets('ProfileSheet Delete Account dialog shows error on failure and pops cleanly on success', (tester) async {
      var shouldFail = true;
      var deleteCalls = 0;

      await _pumpPhoneViewport(
        tester,
        Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => ProfileSheet(
                    name: 'Test Patient',
                    email: 'patient@example.com',
                    role: 'patient',
                    patternEnabled: false,
                    playStoreBuild: true,
                    onDeleteAccount: () async {
                      deleteCalls++;
                      if (shouldFail) {
                        throw Exception('Could not reach privacy@iasomed.com server.');
                      }
                    },
                  ),
                );
              },
              child: const Text('Open Profile'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Profile'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileSheet), findsOneWidget);

      final deleteTile = find.text('Delete Account');
      await tester.ensureVisible(deleteTile);
      await tester.tap(deleteTile);
      await tester.pumpAndSettle();

      expect(find.text('Delete Account?'), findsOneWidget);
      final deleteForeverBtn = find.widgetWithText(FilledButton, 'Delete Forever');
      expect(tester.widget<FilledButton>(deleteForeverBtn).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'DELETE');
      await tester.pump();
      expect(tester.widget<FilledButton>(deleteForeverBtn).onPressed, isNotNull);

      // Failure keeps dialog open and displays error inline
      await tester.tap(deleteForeverBtn);
      await tester.pumpAndSettle();
      expect(deleteCalls, 1);
      expect(find.text('Delete Account?'), findsOneWidget);
      expect(find.textContaining('privacy@iasomed.com'), findsOneWidget);
      expect(find.byType(ProfileSheet), findsOneWidget);

      // Success pops dialog and ProfileSheet cleanly
      shouldFail = false;
      await tester.tap(deleteForeverBtn);
      await tester.pumpAndSettle();
      expect(deleteCalls, 2);
      expect(find.text('Delete Account?'), findsNothing);
      expect(find.byType(ProfileSheet), findsNothing);
    });

    testWidgets('ProfileSheet Privacy Policy falls back to clipboard when launcher fails', (tester) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map?)?['text']?.toString();
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pumpPhoneViewport(
        tester,
        ProfileSheet(
          name: 'Test Patient',
          email: 'patient@example.com',
          role: 'patient',
          patternEnabled: false,
          playStoreBuild: true,
          openExternalUrl: (_) async => false,
        ),
      );

      await tester.tap(find.text('Privacy Policy'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(copiedText, AppConfig.privacyPolicyUrl);
      expect(
        find.text('Privacy Policy link copied: ${AppConfig.privacyPolicyUrl}'),
        findsOneWidget,
      );
    });
  });

  group('Permission denial handling', () {
    test('friendlyPickerError maps Android permission denials cleanly', () {
      expect(
        friendlyPickerError(
          PlatformException(code: 'camera_access_denied'),
          source: 'camera',
        ),
        'Camera permission was denied. Allow Camera in Android Settings to scan reports.',
      );
      expect(
        friendlyPickerError(
          PlatformException(code: 'photo_access_denied'),
          source: 'gallery',
        ),
        'Photos access was denied. You can still pick PDF files or enable Photos in Settings.',
      );
      expect(
        friendlyPickerError(
          PlatformException(code: 'read_external_storage_denied'),
          source: 'pdf',
        ),
        'File access was denied or unavailable. Please grant access and try again.',
      );
      expect(
        friendlyPickerError(Exception('Hardware busy'), source: 'camera'),
        'Could not open camera. Please check camera availability and try again.',
      );
      expect(
        friendlyPickerError(Exception('Gallery crash'), source: 'gallery'),
        'Could not open gallery. Please check Photos access and try again.',
      );
      expect(
        friendlyPickerError(Exception('Picker closed'), source: 'pdf'),
        'Could not pick PDF files. Please grant file access and try again.',
      );
    });

    test('AppUpdater.ensureNotificationPermission returns safely for standard and Play builds', () async {
      final standardUpdater = AppUpdater(playStoreBuild: false);
      final playUpdater = AppUpdater(playStoreBuild: true);

      expect(await standardUpdater.ensureNotificationPermission(), isTrue);
      expect(await playUpdater.ensureNotificationPermission(), isTrue);
    });
  });

  group('Medical disclaimer compliance', () {
    testWidgets('MedicalDisclaimerBanner renders required educational text in standard and compact modes', (tester) async {
      for (final compact in [false, true]) {
        await tester.pumpWidget(
          _wrapCompactPhone(MedicalDisclaimerBanner(compact: compact)),
        );
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Educational & informational tool only'), findsOneWidget);
        expect(find.textContaining('Always consult a licensed doctor'), findsOneWidget);
      }

      const lower = MedicalDisclaimerBanner.disclaimerText;
      expect(lower.toLowerCase(), isNot(contains('cure')));
      expect(lower.toLowerCase(), isNot(contains('replace your doctor')));
      expect(lower.toLowerCase(), isNot(contains('replaces doctor')));
    });
  });

  group('Share IASO Med flavor URLs & ProfileSheet sharing', () {
    test('AppConfig.shareUrlFor and shareMessageFor match build flavor', () {
      expect(
        AppConfig.shareUrlFor(playStoreBuild: true),
        'https://play.google.com/store/apps/details?id=com.iasomed.mobile',
      );
      expect(
        AppConfig.shareUrlFor(playStoreBuild: false),
        'https://github.com/SeeramGiridhar/IASO-MED/releases/latest',
      );
      expect(
        AppConfig.shareMessageFor(playStoreBuild: true),
        contains('https://play.google.com/store/apps/details?id=com.iasomed.mobile'),
      );
      expect(
        AppConfig.shareMessageFor(playStoreBuild: false),
        contains('https://github.com/SeeramGiridhar/IASO-MED/releases/latest'),
      );
    });

    testWidgets('ProfileSheet invokes platform shareText for both Play Store and GitHub APK builds', (tester) async {
      const channel = MethodChannel('com.iasomed.mobile/platform');
      String? sharedText;
      String? sharedSubject;

      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async {
          if (call.method == 'shareText') {
            final args = call.arguments as Map?;
            sharedText = args?['text']?.toString();
            sharedSubject = args?['subject']?.toString();
            return true;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      for (final isPlay in [true, false]) {
        sharedText = null;
        sharedSubject = null;

        await _pumpPhoneViewport(
          tester,
          ProfileSheet(
            name: 'Seeram Giridhar',
            email: 'giridhar@example.com',
            role: 'patient',
            patternEnabled: false,
            playStoreBuild: isPlay,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Share IASO Med'), findsOneWidget);

        await tester.ensureVisible(find.text('Share IASO Med'));
        await tester.tap(find.text('Share IASO Med'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(sharedText, contains(AppConfig.shareUrlFor(playStoreBuild: isPlay)));
        expect(sharedSubject, 'IASO Med — Health Companion');
      }
    });

    testWidgets('ProfileSheet falls back to clipboard when shareText throws or is unavailable', (tester) async {
      const channel = MethodChannel('com.iasomed.mobile/platform');
      String? copiedUrl;

      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async {
          if (call.method == 'shareText') {
            throw PlatformException(code: 'UNAVAILABLE', message: 'No share target');
          }
          return null;
        },
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedUrl = (call.arguments as Map?)?['text']?.toString();
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await _pumpPhoneViewport(
        tester,
        const ProfileSheet(
          name: 'Seeram Giridhar',
          email: 'giridhar@example.com',
          role: 'patient',
          patternEnabled: false,
          playStoreBuild: true,
        ),
      );

      await tester.ensureVisible(find.text('Share IASO Med'));
      await tester.tap(find.text('Share IASO Med'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(copiedUrl, AppConfig.shareUrlFor(playStoreBuild: true));
      expect(find.text('Share link copied to clipboard.'), findsOneWidget);
    });
  });

  group('AiChatTab ultra-compact viewport & 1.8x font scale regressions', () {
    testWidgets('AppShell switching to AI Chat at 360x640 with 1.8x textScaler has zero overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(1.8),
            ),
            child: const AppShell(
              userId: null,
              userName: 'Seeram Giridhar',
              userRole: 'patient',
              playStoreBuild: true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('AI Chat'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('AiChatTab inside Scaffold with MaterialBanner + bottom bar at 360x640 and 1.5x textScaler has zero overflow', (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('iaso_ai_banner_test_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      final cache = AiChatCache(
        diskFileProvider: () async =>
            File('${tempDir.path}${Platform.pathSeparator}ai_chat_cache.json'),
      );
      final api = IasoApiClient(
        baseUrl: 'https://iaso-med.vercel.app',
        client: MockClient((_) async => http.Response('{"text":"ok"}', 200)),
        tokenProvider: () => 'test-token',
      );

      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(1.5),
            ),
            child: Scaffold(
              appBar: AppBar(title: const Text('AI Health Chat')),
              body: Column(
                children: [
                  const MaterialBanner(
                    content: Text('Update v1.2.0 available (20.0 MB)'),
                    actions: [
                      TextButton(onPressed: null, child: Text('VIEW UPDATE')),
                    ],
                  ),
                  Expanded(
                    child: AiChatTab(apiClient: api, chatCache: cache),
                  ),
                ],
              ),
              bottomNavigationBar: const SizedBox(height: 68),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('AiChatTab at 320x568 with 1.8x textScaler has zero overflow', (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('iaso_ai_320_test_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      final cache = AiChatCache(
        diskFileProvider: () async =>
            File('${tempDir.path}${Platform.pathSeparator}ai_chat_cache.json'),
      );
      final api = IasoApiClient(
        baseUrl: 'https://iaso-med.vercel.app',
        client: MockClient((_) async => http.Response('{"text":"ok"}', 200)),
        tokenProvider: () => 'test-token',
      );

      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(1.8),
            ),
            child: Scaffold(
              body: AiChatTab(apiClient: api, chatCache: cache),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
