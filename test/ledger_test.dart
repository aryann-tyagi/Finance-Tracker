import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/ledger.dart';
import 'package:pocket_ledger/main.dart';

Map<String, dynamic> record({
  String id = 'one',
  String kind = 'expense',
  String status = 'posted',
  String person = '',
  int amount = 25000,
}) => {
  'id': id,
  'amount': amount,
  'direction': kind == 'income' ? 'credit' : 'debit',
  'kind': kind,
  'person': person,
  'hint': '',
  'source': 'Manual entry',
  'status': status,
  'duplicateOf': '',
  'time': 1700000000000,
};

Map<String, dynamic> snapshot(List<Map<String, dynamic>> entries) => {
  'entries': entries,
  'sources': <String>[],
  'consent': false,
  'listenerEnabled': false,
  'notificationsEnabled': false,
  'captureError': false,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Money remains integer paise and rejects invalid inputs', () {
    expect(parseAmount('0.01'), 1);
    expect(parseAmount('9999999999.99'), 999999999999);
    expect(parseAmount('12.3'), 1230);
    for (final text in ['0', '-1', '1.005', '1,000', 'NaN', '1e3', '']) {
      expect(parseAmount(text), isNull, reason: text);
    }
    expect(money(105), '₹1.05');
    expect(money(123456789), '₹12,34,567.89');
    expect(money(-123456), '₹-1,234.56');
  });

  test(
    'Totals exclude unconfirmed duplicates, transfers, and ignored rows',
    () {
      final data = LedgerSnapshot(
        snapshot([
          record(),
          record(id: 'two', status: 'review'),
          record(id: 'three', status: 'ignored'),
          record(id: 'four', kind: 'transfer'),
          record(id: 'five', kind: 'income', amount: 60000),
        ]),
      );
      expect(data.total('expense'), 25000);
      expect(data.total('income'), 60000);
      expect(data.entries.where((e) => e.needsReview).length, 3);
    },
  );

  testWidgets(
    'Manual entry validates amount and saves integer value over the bridge',
    (tester) async {
      final entries = <Map<String, dynamic>>[];
      MethodCall? saved;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        LedgerApi.channel,
        (call) async {
          if (call.method == 'snapshot') return snapshot(entries);
          if (call.method == 'add') {
            saved = call;
            entries.add(
              record(
                person: call.arguments['person'] as String,
                amount: call.arguments['amount'] as int,
              ),
            );
          }
          return null;
        },
      );
      await tester.pumpWidget(const PocketLedgerApp());
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Your ledger starts here'),
        250,
      );
      expect(find.text('Your ledger starts here'), findsOneWidget);
      await tester.tap(find.text('Add entry'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), '125.50');
      await tester.enterText(find.byType(TextFormField).at(1), 'Asha');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved?.arguments['amount'], 12550);
      expect(saved?.arguments['person'], 'Asha');
      expect(find.text('Asha'), findsOneWidget);
    },
  );

  testWidgets('A notification tap opens the saved recipient form', (
    tester,
  ) async {
    var pending = 'one';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      LedgerApi.channel,
      (call) async {
        if (call.method == 'snapshot') return snapshot([record()]);
        if (call.method == 'takePrompt') {
          final id = pending;
          pending = '';
          return id.isEmpty ? null : id;
        }
        return null;
      },
    );
    await tester.pumpWidget(const PocketLedgerApp());
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Person or merchant (optional)'), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
  });
  testWidgets('An existing expense can be corrected to incoming income', (
    tester,
  ) async {
    final row = record(person: 'Asha');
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
    await tester.scrollUntilVisible(find.text('Asha'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Incoming'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byType(DropdownButtonFormField<String>),
          )
          .initialValue,
      'income',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved?.arguments['id'], 'one');
    expect(saved?.arguments['direction'], 'credit');
    expect(saved?.arguments['kind'], 'income');
    final updated = LedgerSnapshot(snapshot([row]));
    expect(updated.total('expense'), 0);
    expect(updated.total('income'), 25000);
  });

  testWidgets('Unknown directions stay out of totals until explicitly chosen', (
    tester,
  ) async {
    final row = record(kind: 'unclassified', status: 'review')
      ..['direction'] = 'unknown';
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
    expect(LedgerSnapshot(snapshot([row])).total('expense'), 0);
    expect(LedgerSnapshot(snapshot([row])).total('income'), 0);
    await tester.pumpWidget(const PocketLedgerApp());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Confirm money direction'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm money direction'));
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(FilledButton, 'Confirm entry');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.tap(find.text('Incoming'));
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(saved?.arguments['direction'], 'credit');
    expect(saved?.arguments['kind'], 'income');
    expect(LedgerSnapshot(snapshot([row])).total('income'), 25000);
  });
}
