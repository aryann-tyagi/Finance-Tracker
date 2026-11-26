import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/ledger.dart';
import 'package:pocket_ledger/main.dart';
import 'ledger_test.dart' show record, snapshot;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Lent money excludes repayments, ignored and review entries from outstanding',
    () {
      final open = record(kind: 'loan', person: 'Asha')
        ..['dueDate'] = '2026-12-01';
      final repaid = {...open, 'id': 'repaid', 'repaid': true};
      final incoming = {...open, 'id': 'incoming', 'direction': 'credit'};
      final data = LedgerSnapshot(
        snapshot([
          open,
          repaid,
          incoming,
          {...open, 'id': 'excluded', 'status': 'ignored'},
          {...open, 'id': 'review', 'status': 'review'},
        ]),
      );
      expect(data.outstandingLoans, 25000);
      expect(data.total('expense'), 0);
      expect(data.total('income'), 0);
      expect(Entry(open).overdueAt(DateTime(2026, 12, 1, 23)), false);
      expect(Entry(open).overdueAt(DateTime(2026, 12, 2)), true);
      expect(Entry(repaid).overdueAt(DateTime(2026, 12, 2)), false);
      expect(Entry(record()).dueDate, isNull);
      expect(
        Entry(record(kind: 'loan')).loanStatus(DateTime(2026)),
        'Add expected repayment date',
      );
    },
  );

  testWidgets(
    'Lending requires a borrower and date then persists the selected calendar date',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final entries = <Map<String, dynamic>>[];
      MethodCall? saved;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        LedgerApi.channel,
        (call) async {
          if (call.method == 'snapshot') return snapshot(entries);
          if (call.method == 'add') {
            saved = call;
            entries.add({
              ...record(kind: 'loan'),
              ...Map<String, dynamic>.from(call.arguments as Map),
            });
          }
          return null;
        },
      );
      await tester.pumpWidget(const PocketLedgerApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Loans'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lend money'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), '500');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      expect(find.text('Enter who you are lending to.'), findsOneWidget);
      expect(find.text('Choose an expected repayment date.'), findsOneWidget);
      await tester.ensureVisible(find.byType(TextFormField).at(1));
      await tester.enterText(find.byType(TextFormField).at(1), 'Asha');
      await tester.ensureVisible(find.byKey(const Key('repaymentDate')));
      await tester.tap(find.byKey(const Key('repaymentDate')));
      await tester.pumpAndSettle();
      // The picker defaults to today; dates are stored without a timezone.
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved?.arguments['dueDate'], calendarDate(DateTime.now()));
      expect(saved?.arguments['person'], 'Asha');
      expect(saved?.arguments['kind'], 'loan');
      expect(saved?.arguments['amount'], 50000);
      expect(saved?.arguments['repaid'], false);
      expect(find.text('Asha'), findsOneWidget);
    },
  );

  testWidgets(
    'Existing loan date survives reopening and marking fully repaid',
    (tester) async {
      final row = record(kind: 'loan', person: 'Asha')
        ..['dueDate'] = '2026-12-01';
      MethodCall? saved;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        LedgerApi.channel,
        (call) async {
          if (call.method == 'snapshot') return snapshot([row]);
          if (call.method == 'update') {
            saved = call;
            row.addAll(Map<String, dynamic>.from(call.arguments as Map));
          }
          return null;
        },
      );
      await tester.pumpWidget(const PocketLedgerApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Loans'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Asha'));
      await tester.pumpAndSettle();
      expect(find.text('Expected: 1/12/2026'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('loanRepaid')));
      await tester.tap(find.byKey(const Key('loanRepaid')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved?.arguments['repaid'], true);
      expect(saved?.arguments['dueDate'], '2026-12-01');
      expect(LedgerSnapshot(snapshot([row])).outstandingLoans, 0);
      expect(find.text('Repaid'), findsWidgets);
    },
  );
}
