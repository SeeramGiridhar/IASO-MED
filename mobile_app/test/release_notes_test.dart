import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iaso_med_mobile/features/shared/profile_tab.dart';
import 'package:iaso_med_mobile/features/shared/release_notes_data.dart';
import 'package:iaso_med_mobile/features/shared/release_notes_screen.dart';

void main() {
  group('ReleaseNotes data integrity', () {
    test('contains unique non-empty versions from v1.2.0 down to v1.0.1', () {
      final versions = kAppReleaseNotes.map((e) => e.version).toList();
      expect(versions.toSet().length, equals(versions.length));
      expect(versions, containsAll(['v1.2.0', 'v1.1.1', 'v1.1.0', 'v1.0.1']));
      for (final entry in kAppReleaseNotes) {
        expect(entry.date, isNotEmpty);
        expect(entry.headline, isNotEmpty);
        expect(entry.sections, isNotEmpty);
        for (final section in entry.sections) {
          expect(section.items, isNotEmpty);
        }
      }
    });
  });

  group('ReleaseNotesScreen & ProfileSheet tile', () {
    testWidgets('renders without overflow on 320x568 with 1.8x text scale', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.8)),
            child: ReleaseNotesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Release Notes'), findsOneWidget);
      expect(find.text('v1.2.0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ProfileSheet shows Release Notes tile in Play Store builds and opens screen', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProfileSheet(
              name: 'Giridhar',
              email: 'test@example.com',
              role: 'patient',
              patternEnabled: false,
              playStoreBuild: true,
            ),
          ),
        ),
      );

      final tile = find.text('Release Notes & Changes');
      expect(tile, findsOneWidget);
      expect(find.text('App Updates'), findsNothing);

      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.text('Release Notes'), findsOneWidget);
      expect(find.text('v1.2.0'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('v1.1.1'), 400);
      expect(find.text('v1.1.1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
