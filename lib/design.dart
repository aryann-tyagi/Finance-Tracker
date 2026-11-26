import 'package:flutter/material.dart';
import 'ledger.dart';

// A quiet, paper-and-ink palette. Color communicates state, not decoration.
const ink = Color(0xff202824);
const muted = Color(0xff69716b);
const paper = Color(0xfff7f7f2);
const line = Color(0xffe2e5dc);
const forest = Color(0xff244d3c);
const positive = Color(0xff32684d);
const rust = Color(0xff99583a);
const numberStyle = TextStyle(
  fontFeatures: [FontFeature.tabularFigures()],
  letterSpacing: -0.6,
);

ThemeData ledgerTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'LedgerSans',
    colorScheme: ColorScheme.fromSeed(
      seedColor: forest,
      primary: forest,
      surface: paper,
      onSurface: ink,
      outline: muted,
      outlineVariant: line,
    ),
  );
  return base.copyWith(
    scaffoldBackgroundColor: paper,
    textTheme: base.textTheme
        .apply(bodyColor: ink, displayColor: ink)
        .copyWith(
          headlineLarge: const TextStyle(
            fontFamily: 'LedgerSans',
            fontSize: 34,
            height: 1.15,
            letterSpacing: -1.2,
            fontWeight: FontWeight.w500,
            color: ink,
          ),
          titleMedium: const TextStyle(
            fontFamily: 'LedgerSans',
            fontSize: 16,
            height: 1.4,
            fontWeight: FontWeight.w500,
            color: ink,
          ),
          bodyMedium: const TextStyle(
            fontFamily: 'LedgerSans',
            fontSize: 14,
            height: 1.5,
            color: muted,
          ),
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 24,
      toolbarHeight: 68,
      titleTextStyle: TextStyle(
        fontFamily: 'LedgerSans',
        color: ink,
        fontSize: 17,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.4,
      ),
    ),
    dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 76,
      indicatorColor: const Color(0xffe3eadf),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'LedgerSans',
          fontSize: 11,
          fontWeight:
              states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w400,
          color: states.contains(WidgetState.selected) ? forest : muted,
        ),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: ink,
      foregroundColor: Colors.white,
      elevation: 2,
      highlightElevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      extendedTextStyle: const TextStyle(
        fontFamily: 'LedgerSans',
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xfff1f3ed),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: forest, width: 1.5),
      ),
      labelStyle: const TextStyle(color: muted, fontSize: 14),
    ),
    dialogTheme: DialogTheme(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: const TextStyle(
        fontFamily: 'LedgerSans',
        color: ink,
        fontSize: 24,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.6,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        side: const BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

class PageHeading extends StatelessWidget {
  const PageHeading(this.title, this.subtitle, {super.key});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 7),
        Text(subtitle),
      ],
    ),
  );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.title, {this.detail, super.key});
  final String title;
  final String? detail;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (detail != null)
          Text(detail!, style: const TextStyle(fontSize: 12, color: muted)),
      ],
    ),
  );
}

class BalancePanel extends StatelessWidget {
  const BalancePanel({
    required this.label,
    required this.amount,
    required this.footnote,
    this.children = const [],
    super.key,
  });
  final String label, footnote;
  final int amount;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: forest,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xffd4e1d6),
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 12),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            money(amount),
            style: numberStyle.copyWith(
              color: Colors.white,
              fontSize: 38,
              height: 1.15,
              fontWeight: FontWeight.w400,
              letterSpacing: -1.4,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          footnote,
          style: const TextStyle(
            color: Color(0xffc6d6c9),
            fontSize: 12,
            height: 1.5,
          ),
        ),
        ...children,
      ],
    ),
  );
}

Widget summaryMetric(String label, int amount, {bool income = false}) =>
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                income ? Icons.south_west : Icons.north_east,
                size: 13,
                color: const Color(0xffc6d6c9),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xffd4e1d6),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              money(amount),
              style: numberStyle.copyWith(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );

class LedgerRow extends StatelessWidget {
  const LedgerRow(
    this.entry, {
    required this.onTap,
    this.loan = false,
    super.key,
  });
  final Entry entry;
  final VoidCallback onTap;
  final bool loan;
  @override
  Widget build(BuildContext context) {
    final incoming = entry.direction == 'credit';
    final overdue = entry.overdueAt(DateTime.now());
    final name =
        entry.person.isNotEmpty
            ? entry.person
            : entry.direction == 'unknown'
            ? 'Confirm money direction'
            : incoming
            ? 'Money received'
            : 'Who did you pay?';
    final status =
        loan
            ? entry.loanStatus(DateTime.now())
            : entry.status == 'review'
            ? 'Needs confirmation'
            : entry.status == 'ignored'
            ? 'Excluded from totals'
            : entry.isLent
            ? entry.loanStatus(DateTime.now())
            : null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 17),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: line)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stacked =
                  MediaQuery.textScalerOf(context).scale(14) > 20 ||
                  constraints.maxWidth < 310;
              final amount = Text(
                '${loan || entry.direction == 'unknown'
                    ? ''
                    : incoming
                    ? '+'
                    : '−'}${money(entry.amount)}',
                style: numberStyle.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color:
                      entry.status == 'ignored'
                          ? muted
                          : incoming && !loan
                          ? positive
                          : ink,
                ),
              );
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xffe9ece4),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      loan
                          ? (entry.repaid ? Icons.done : Icons.north_east)
                          : entry.direction == 'unknown'
                          ? Icons.help_outline
                          : incoming
                          ? Icons.south_west
                          : Icons.north_east,
                      size: 18,
                      color: forest,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 15,
                            color: ink,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          loan
                              ? 'Money lent'
                              : classificationLabel(
                                entry.kind,
                                entry.direction,
                              ),
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                        if (status != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              status,
                              style: TextStyle(
                                fontSize: 12,
                                color:
                                    overdue || entry.status == 'review'
                                        ? rust
                                        : muted,
                              ),
                            ),
                          ),
                        if (stacked)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: amount,
                          ),
                      ],
                    ),
                  ),
                  if (!stacked) ...[
                    const SizedBox(width: 10),
                    Flexible(
                      fit: FlexFit.tight,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          FittedBox(fit: BoxFit.scaleDown, child: amount),
                          const SizedBox(height: 6),
                          Text(
                            displayDate(entry.time),
                            style: const TextStyle(fontSize: 11, color: muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class QuietNotice extends StatelessWidget {
  const QuietNotice(this.title, this.message, {this.onTap, super.key});
  final String title, message;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Material(
      color: const Color(0xffeef0e8),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, size: 18, color: forest),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      message,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                const Icon(Icons.chevron_right, size: 18, color: muted),
            ],
          ),
        ),
      ),
    ),
  );
}
