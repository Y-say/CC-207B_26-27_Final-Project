import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meditech/models/branch_settings.dart';
import 'package:meditech/models/pharmacy_application.dart';
import 'package:meditech/models/signed_in_account.dart';
import 'package:meditech/providers/branch_settings_providers.dart';
import 'package:meditech/providers/session_providers.dart';
import 'package:meditech/screens/pharmacy/branch_settings/branch_settings_screen.dart';
import 'package:meditech/services/branch_settings_service.dart';

class _FakeBranchSettingsService implements BranchSettingsService {
  _FakeBranchSettingsService({this.fdaLtoExpiry});

  final DateTime? fdaLtoExpiry;
  String? savedAddress;
  List<DayHours>? savedHours;
  int updateCount = 0;

  @override
  Future<BranchSettings> loadSettings() async {
    return BranchSettings(
      branchId: 'b-1',
      pharmacyName: 'Supreme Pharmacy',
      branchName: 'La Paz Branch',
      address: 'La Paz, Iloilo City',
      contactNumber: '09171234567',
      operatingHours: 'Mon-Sun, 8:00 AM – 9:00 PM',
      hours: [
        for (var weekday = 0; weekday < 7; weekday++)
          DayHours(weekday: weekday, opensAt: '08:00:00', closesAt: '21:00:00'),
      ],
      fdaLto: 'LTO-3000-000001',
      fdaLtoExpiry: fdaLtoExpiry,
    );
  }

  @override
  Future<void> updateSettings({
    required String branchId,
    required String address,
    required String contactNumber,
    required List<DayHours> hours,
    double? latitude,
    double? longitude,
    bool updateBranchDetails = true,
  }) async {
    updateCount++;
    savedAddress = address;
    savedHours = hours;
  }
}

class _OwnerSession extends SessionNotifier {
  @override
  SignedInAccount? build() {
    return const SignedInAccount(
      accountType: 'pharmacy',
      state: 'active',
      role: 'owner',
      branchId: 'b-1',
    );
  }
}

class _StaffSession extends SessionNotifier {
  @override
  SignedInAccount? build() {
    return const SignedInAccount(
      accountType: 'pharmacy',
      state: 'active',
      role: 'staff',
      branchId: 'b-1',
    );
  }
}

void main() {
  testWidgets(
    'BranchSettingsScreen renders branch details and FDA LTO for owner',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            branchSettingsServiceProvider.overrideWithValue(
              _FakeBranchSettingsService(),
            ),
            sessionProvider.overrideWith(_OwnerSession.new),
          ],
          child: const MaterialApp(home: BranchSettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Branch settings'), findsOneWidget);
      expect(find.text('Supreme Pharmacy'), findsOneWidget);
      expect(find.text('La Paz Branch'), findsOneWidget);
      expect(find.text('Save changes'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).last).enabled,
        isTrue,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).last).readOnly,
        isTrue,
      );
      expect(find.textContaining('FDA License to Operate'), findsOneWidget);
      expect(find.textContaining('PRC'), findsNothing);
      expect(find.text('Pharmacy picture'), findsOneWidget);
    },
  );

  testWidgets(
    'BranchSettingsScreen hides save for staff and has no PRC fields',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            branchSettingsServiceProvider.overrideWithValue(
              _FakeBranchSettingsService(),
            ),
            sessionProvider.overrideWith(_StaffSession.new),
          ],
          child: const MaterialApp(home: BranchSettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Branch settings'), findsOneWidget);
      expect(find.text('Save changes'), findsNothing);
      expect(find.textContaining('PRC'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField).last).enabled,
        isFalse,
      );
      await tester.tap(find.byType(TextField).last, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Edit operating hours'), findsNothing);
    },
  );

  testWidgets('saving branch settings shows a success modal', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final service = _FakeBranchSettingsService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          branchSettingsServiceProvider.overrideWithValue(service),
          sessionProvider.overrideWith(_OwnerSession.new),
        ],
        child: const MaterialApp(home: BranchSettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final saveButton = find.ancestor(
      of: find.text('Save changes'),
      matching: find.byType(ElevatedButton),
    );
    expect(tester.widget<ElevatedButton>(saveButton).onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, 'La Paz, Iloilo City');
    await tester.pumpAndSettle();
    expect(tester.widget<ElevatedButton>(saveButton).onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, '99 New Street');
    await tester.pumpAndSettle();
    expect(tester.widget<ElevatedButton>(saveButton).onPressed, isNotNull);

    await tester.tap(find.text('Save changes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(service.updateCount, 1);
    expect(service.savedAddress, '99 New Street');
    expect(find.text('Branch settings saved'), findsOneWidget);
    expect(
      find.text('Your branch details have been updated successfully.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
  });

  testWidgets('only owner can edit and save the weekly operating schedule', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final service = _FakeBranchSettingsService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          branchSettingsServiceProvider.overrideWithValue(service),
          sessionProvider.overrideWith(_OwnerSession.new),
        ],
        child: const MaterialApp(home: BranchSettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).last);
    await tester.pumpAndSettle();

    expect(find.text('Edit operating hours'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes'), findsNothing);

    await tester.tap(find.byType(TextField).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply schedule'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes'), findsOneWidget);

    await tester.tap(find.text('Save changes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(service.updateCount, 1);
    expect(service.savedHours, isNotNull);
    expect(
      service.savedHours!.firstWhere((day) => day.weekday == 1).isClosed,
      isTrue,
    );

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
  });

  testWidgets('invalid branch address prevents saving', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final service = _FakeBranchSettingsService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          branchSettingsServiceProvider.overrideWithValue(service),
          sessionProvider.overrideWith(_OwnerSession.new),
        ],
        child: const MaterialApp(home: BranchSettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '123');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(service.updateCount, 0);
    expect(find.text('Include a street or locality name.'), findsOneWidget);
  });

  testWidgets(
    'discarding branch edits asks for confirmation and restores values',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            branchSettingsServiceProvider.overrideWithValue(
              _FakeBranchSettingsService(),
            ),
            sessionProvider.overrideWith(_OwnerSession.new),
          ],
          child: const MaterialApp(home: BranchSettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '99 New Street');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Discard changes'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);

      await tester.tap(find.text('Discard changes').last);
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'La Paz, Iloilo City',
      );
      expect(find.text('Discard changes'), findsNothing);
    },
  );

  testWidgets(
    'BranchSettingsScreen shows LTO renewal checklist when expiry is within 60 days',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final soon = DateTime.now().add(const Duration(days: 14));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            branchSettingsServiceProvider.overrideWithValue(
              _FakeBranchSettingsService(fdaLtoExpiry: soon),
            ),
            sessionProvider.overrideWith(_OwnerSession.new),
          ],
          child: const MaterialApp(home: BranchSettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('LTO expiring soon'), findsOneWidget);
      expect(
        find.textContaining('not while the pharmacy is still online'),
        findsOneWidget,
      );
    },
  );
}
