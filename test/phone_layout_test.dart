import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/ledger.dart';
import 'package:pocket_ledger/main.dart';
import 'ledger_test.dart' show record, snapshot;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await (FontLoader('LedgerSans')
      ..addFont(rootBundle.load('assets/fonts/roboto-regular.ttf'))).load();
    await (FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  testWidgets('Small phone supports larger text on every tab', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      LedgerApi.channel,
      (call) async {
        if (call.method == 'snapshot') {
          return snapshot([
            record(
              person: 'A long recipient name to check wrapping',
              amount: 123456789,
            ),
            {
              ...record(id: 'loan', kind: 'loan', person: 'Asha'),
              'dueDate': '2026-12-05',
            },
          ]);
        }
        return null;
      },
    );
    await tester.pumpWidget(const PocketLedgerApp());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final tab in ['Review', 'Loans', 'Settings']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets(
    'Phone layout renders the activity and entry form without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        LedgerApi.channel,
        (call) async {
          if (call.method == 'snapshot') {
            return snapshot([
                record(
                  id: 'salary',
                  kind: 'income',
                  person: 'Monthly salary',
                  amount: 6500000,
                ),
                record(id: 'asha', person: 'Asha', amount: 125050),
                record(id: 'coffee', person: 'Coffee House', amount: 28000),
                {
                  ...record(
                    id: 'loan',
                    kind: 'loan',
                    person: 'Rohan',
                    amount: 200000,
                  ),
                  'dueDate': '2026-12-05',
                },
                record(
                  id: 'review',
                  status: 'review',
                  person: 'Bookshop',
                  amount: 65000,
                ),
              ])
              ..['consent'] = true
              ..['listenerEnabled'] = true
              ..['notificationsEnabled'] = true
              ..['sources'] = ['example.bank'];
          }
          return null;
        },
      );
      await tester.pumpWidget(
        const RepaintBoundary(key: Key('preview'), child: PocketLedgerApp()),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(const Key('preview')),
        matchesGoldenFile('goldens/activity.png'),
      );
      await tester.tap(find.text('Add entry'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(const Key('preview')),
        matchesGoldenFile('goldens/entry.png'),
      );
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      for (final tab in ['Review', 'Loans', 'Settings']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byKey(const Key('preview')),
          matchesGoldenFile('goldens/${tab.toLowerCase()}.png'),
        );
      }
    },
  );
}
