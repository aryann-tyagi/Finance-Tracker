import 'package:flutter/services.dart';

int? parseAmount(String value) {
  final text = value.trim();
  if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(text)) return null;
  final pieces = text.split('.');
  final amount =
      int.parse(pieces[0]) * 100 +
      (pieces.length == 2 ? int.parse(pieces[1].padRight(2, '0')) : 0);
  return amount > 0 && amount <= 999999999999 ? amount : null;
}

String money(int minor) {
  final whole = (minor.abs() ~/ 100).toString();
  var grouped = whole;
  if (whole.length > 3) {
    final prefix = whole.substring(0, whole.length - 3);
    final groups = <String>[];
    for (var end = prefix.length; end > 0; end -= 2) {
      groups.insert(0, prefix.substring(end >= 2 ? end - 2 : 0, end));
    }
    grouped = '${groups.join(',')},${whole.substring(whole.length - 3)}';
  }
  return '₹${minor < 0 ? '-' : ''}$grouped.${(minor.abs() % 100).toString().padLeft(2, '0')}';
}

String calendarDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String displayDate(DateTime date) => '${date.day}/${date.month}/${date.year}';
String classificationLabel(String kind, String direction) =>
    kind == 'loan'
        ? (direction == 'debit' ? 'Money lent' : 'Loan / repayment received')
        : kind[0].toUpperCase() + kind.substring(1);

class Entry {
  Entry(Map<dynamic, dynamic> json)
    : id = json['id'] as String,
      amount = (json['amount'] as num).toInt(),
      direction = json['direction'] as String,
      kind = json['kind'] as String,
      person = json['person'] as String? ?? '',
      hint = json['hint'] as String? ?? '',
      source = json['source'] as String,
      status = json['status'] as String,
      duplicateOf = json['duplicateOf'] as String? ?? '',
      dueDate = DateTime.tryParse(json['dueDate'] as String? ?? ''),
      repaid = json['repaid'] == true,
      time = DateTime.fromMillisecondsSinceEpoch((json['time'] as num).toInt());

  final String id, direction, kind, person, hint, source, status, duplicateOf;
  final int amount;
  final DateTime time;
  final DateTime? dueDate;
  final bool repaid;
  bool get isLent => kind == 'loan' && direction == 'debit';
  bool overdueAt(DateTime now) =>
      included &&
      isLent &&
      !repaid &&
      dueDate != null &&
      dueDate!.isBefore(DateTime(now.year, now.month, now.day));
  String loanStatus(DateTime now) =>
      repaid
          ? 'Repaid'
          : dueDate == null
          ? 'Add expected repayment date'
          : '${overdueAt(now) ? 'Overdue' : 'Due'} ${displayDate(dueDate!)}';
  bool get needsReview =>
      status == 'review' ||
      (status == 'posted' && direction == 'debit' && person.isEmpty);
  bool get included => status == 'posted';
}

class LedgerSnapshot {
  LedgerSnapshot(Map<dynamic, dynamic> json)
    : entries =
          (json['entries'] as List)
              .map((e) => Entry(e as Map<dynamic, dynamic>))
              .toList(),
      sources = List<String>.from(json['sources'] as List),
      consent = json['consent'] == true,
      listenerEnabled = json['listenerEnabled'] == true,
      notificationsEnabled = json['notificationsEnabled'] == true,
      captureError = json['captureError'] == true;
  final List<Entry> entries;
  final List<String> sources;
  final bool consent, listenerEnabled, notificationsEnabled, captureError;
  int total(String kind) => entries
      .where((e) => e.included && e.kind == kind)
      .fold(0, (sum, e) => sum + e.amount);
  int get outstandingLoans => entries
      .where((e) => e.included && e.isLent && !e.repaid)
      .fold(0, (sum, e) => sum + e.amount);
}

class LedgerApi {
  static const channel = MethodChannel('dev.local.pocket_ledger/ledger');
  Future<LedgerSnapshot> load() async => LedgerSnapshot(
    (await channel.invokeMapMethod<String, dynamic>('snapshot'))!,
  );
  Future<void> call(String method, [Map<String, dynamic>? args]) async {
    await channel.invokeMethod<void>(method, args);
  }

  Future<String?> takePrompt() => channel.invokeMethod<String>('takePrompt');
}
