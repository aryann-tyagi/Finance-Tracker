import 'package:flutter/material.dart';
import 'ledger.dart';
import 'design.dart';

void main() => runApp(const PocketLedgerApp());

class PocketLedgerApp extends StatelessWidget {
  const PocketLedgerApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Pocket Ledger',
    debugShowCheckedModeBanner: false,
    theme: ledgerTheme(),
    home: const LedgerHome(),
  );
}

class LedgerHome extends StatefulWidget {
  const LedgerHome({super.key});
  @override
  State<LedgerHome> createState() => _LedgerHomeState();
}

class _LedgerHomeState extends State<LedgerHome> with WidgetsBindingObserver {
  final api = LedgerApi();
  LedgerSnapshot? data;
  String? error;
  int tab = 0;
  int generation = 0;
  bool editorOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    LedgerApi.channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') await refresh();
    });
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    LedgerApi.channel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    final request = ++generation;
    try {
      final next = await api.load();
      if (!mounted || request != generation) return;
      setState(() {
        data = next;
        error = null;
      });
      // Defer consuming the notification target while another form is open.
      if (!editorOpen) {
        final id = await api.takePrompt();
        if (!mounted || id == null) return;
        final matches = next.entries.where((e) => e.id == id);
        if (matches.isNotEmpty) await edit(matches.first);
      }
    } catch (_) {
      if (mounted && request == generation) {
        setState(
          () =>
              error =
                  'Your ledger could not be opened. No data has been reset. Try again.',
        );
      }
    }
  }

  Future<bool> action(String method, [Map<String, dynamic>? arguments]) async {
    try {
      await api.call(method, arguments);
      await refresh();
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save this change. Your previous data is still safe. Try again.',
            ),
          ),
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = data;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pocket Ledger'),
        actions: [
          IconButton(
            onPressed: refresh,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child:
                error != null
                    ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(error!, textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: refresh,
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                    )
                    : snapshot == null
                    ? const Center(child: CircularProgressIndicator())
                    : tab == 3
                    ? settings(snapshot)
                    : tab == 2
                    ? loans(snapshot)
                    : activity(snapshot),
          ),
        ),
      ),
      floatingActionButton:
          tab == 3 || snapshot == null
              ? null
              : FloatingActionButton.extended(
                onPressed: () => edit(null, lending: tab == 2),
                icon: const Icon(Icons.add),
                label: Text(tab == 2 ? 'Lend money' : 'Add entry'),
              ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (index) => setState(() => tab = index),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            label: 'Activity',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible:
                  snapshot != null &&
                  snapshot.entries.any((e) => e.needsReview),
              child: const Icon(Icons.inbox_outlined),
            ),
            label: 'Review',
          ),
          const NavigationDestination(
            icon: Icon(Icons.handshake_outlined),
            label: 'Loans',
          ),
          const NavigationDestination(
            icon: Icon(Icons.tune),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  Widget activity(LedgerSnapshot snapshot) {
    final entries =
        snapshot.entries.where((e) => tab == 0 || e.needsReview).toList()
          ..sort((a, b) => b.time.compareTo(a.time));
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 112),
        children: [
          PageHeading(
            tab == 0 ? 'Overview' : 'Review',
            tab == 0
                ? 'Your recorded money, at a glance.'
                : 'A few details to put in place.',
          ),
          if (tab == 0) ...[
            BalancePanel(
              label: 'Income less expenses',
              amount: snapshot.total('income') - snapshot.total('expense'),
              footnote: 'All time · Recorded entries, not your bank balance',
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 22),
                  child: Divider(color: Color(0xff52705e)),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    summaryMetric(
                      'Income',
                      snapshot.total('income'),
                      income: true,
                    ),
                    const SizedBox(width: 24),
                    summaryMetric('Expenses', snapshot.total('expense')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Transfers, loans, refunds and unconfirmed entries are excluded.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: muted, height: 1.5),
            ),
            if (snapshot.outstandingLoans > 0)
              QuietNotice(
                'Money lent · ${money(snapshot.outstandingLoans)} outstanding',
                'View borrowers and repayment dates',
                onTap: () => setState(() => tab = 2),
              ),
            if (!snapshot.consent ||
                !snapshot.listenerEnabled ||
                snapshot.sources.isEmpty)
              QuietNotice(
                'Connect your payment alerts',
                'Choose the bank and UPI apps you want to track.',
                onTap: () => setState(() => tab = 3),
              ),
          ] else if (entries.isNotEmpty)
            QuietNotice(
              '${entries.length} to review',
              'Add a person or confirm the payment details. Unconfirmed entries stay out of totals.',
            ),
          if (snapshot.captureError)
            QuietNotice(
              'Some activity may be missing',
              'An alert could not be saved. Check your records and add missing payments. Tap to dismiss this notice.',
              onTap: () => action('acknowledgeError'),
            ),
          SectionLabel(
            tab == 0 ? 'Transactions' : 'Needs attention',
            detail: '${entries.length} entries',
          ),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Column(
                children: [
                  Icon(
                    tab == 0 ? Icons.receipt_long_outlined : Icons.done_all,
                    color: muted,
                    size: 30,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    tab == 0
                        ? 'Your ledger starts here'
                        : 'You’re all caught up',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tab == 0
                        ? 'Add your first income or expense.'
                        : 'New payments to review will appear here.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          for (final entry in entries)
            LedgerRow(entry, onTap: () => edit(entry)),
        ],
      ),
    );
  }

  Widget loans(LedgerSnapshot snapshot) {
    final entries =
        snapshot.entries.where((e) => e.included && e.isLent).toList()
          ..sort((a, b) {
            if (a.repaid != b.repaid) return a.repaid ? 1 : -1;
            return (a.dueDate ?? DateTime(1900)).compareTo(
              b.dueDate ?? DateTime(1900),
            );
          });
    final outstanding = entries.where((e) => !e.repaid).toList();
    final settled = entries.where((e) => e.repaid).toList();
    final overdue =
        outstanding.where((e) => e.overdueAt(DateTime.now())).length;
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 112),
        children: [
          const PageHeading('Money lent', 'Keep track of what comes back.'),
          BalancePanel(
            label: 'Still to be returned',
            amount: snapshot.outstandingLoans,
            footnote: '${outstanding.length} outstanding · $overdue overdue',
          ),
          const SizedBox(height: 12),
          Text(
            'Separate from expenses. Dates are tracked here; reminders are not scheduled.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: muted, height: 1.5),
          ),
          SectionLabel('Outstanding', detail: '${outstanding.length} loans'),
          if (outstanding.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Nothing outstanding. Tap Lend money to record a loan.',
              ),
            ),
          for (final entry in outstanding)
            LedgerRow(entry, loan: true, onTap: () => edit(entry)),
          if (settled.isNotEmpty) ...[
            SectionLabel('Repaid', detail: '${settled.length} loans'),
            for (final entry in settled)
              LedgerRow(entry, loan: true, onTap: () => edit(entry)),
          ],
        ],
      ),
    );
  }

  Widget settings(LedgerSnapshot snapshot) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
    children: [
      const PageHeading('Settings', 'Privacy and payment capture.'),
      const SectionLabel('On this device'),
      const Text(
        'No account, ads or cloud upload. Financial records are encrypted on this device. Uninstalling or clearing app data permanently removes them. This starter has no backup or export.',
      ),
      const SectionLabel('Payment detection'),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: const Text('Allow payment detection'),
        subtitle: const Text('Process notifications from apps you select.'),
        value: snapshot.consent,
        onChanged: (value) async {
          if (!value) {
            await action('settings', {
              'consent': false,
              'sources': snapshot.sources,
            });
            return;
          }
          final agreed = await showDialog<bool>(
            context: context,
            builder:
                (ctx) => AlertDialog(
                  title: const Text('Allow notification access?'),
                  content: const SingleChildScrollView(
                    child: Text(
                      'Android notification access can expose notifications from all apps, including private messages. '
                      'Pocket Ledger checks the source first and processes only the apps you select, even while its screen is closed. '
                      'It extracts transaction details on your device to record payments and remind you to identify recipients. '
                      'Raw notification text is not saved or uploaded. You can pause processing here and revoke access in Android Settings. '
                      'Detection is incomplete and may be wrong; check your records.',
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Not now'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('I agree'),
                    ),
                  ],
                ),
          );
          if (agreed == true) {
            await action('settings', {
              'consent': true,
              'sources': snapshot.sources,
            });
          }
        },
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.apps),
        title: const Text('Choose payment apps'),
        subtitle: Text('${snapshot.sources.length} selected'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => chooseApps(snapshot),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.notifications_active_outlined),
        title: const Text('Android notification access'),
        subtitle: Text(
          snapshot.listenerEnabled
              ? 'Enabled in Android Settings'
              : 'Not enabled',
        ),
        trailing: const Icon(Icons.open_in_new),
        onTap: snapshot.consent ? () => action('openAccess') : null,
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.edit_notifications_outlined),
        title: const Text('Recipient reminders'),
        subtitle: Text(
          snapshot.notificationsEnabled
              ? 'Allowed — banner display depends on your phone settings'
              : 'Disabled — use the Review tab',
        ),
        trailing: const Icon(Icons.open_in_new),
        onTap: () => action('requestReminders'),
      ),
      const Divider(height: 32),
      const Text(
        'Starter coverage',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      const Text(
        'English INR notifications with clear paid, sent, debited, credited or received wording. '
        'Selecting an app does not guarantee its formats are supported. OTPs, requests, failed and pending payments are ignored. '
        'Some notifications may be hidden by Android. You can always add entries manually.',
      ),
      const SizedBox(height: 24),
      OutlinedButton.icon(
        icon: const Icon(Icons.delete_outline),
        label: const Text('Delete all local data'),
        onPressed: () async {
          final confirmed = await showDialog<bool>(
            context: context,
            builder:
                (ctx) => AlertDialog(
                  title: const Text('Delete this ledger?'),
                  content: const Text(
                    'All records and selected apps will be deleted. Detection will be paused. This cannot be undone. Android notification access must be revoked separately in Settings.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Delete all'),
                    ),
                  ],
                ),
          );
          if (confirmed == true) await action('wipe');
        },
      ),
    ],
  );

  Future<void> chooseApps(LedgerSnapshot snapshot) async {
    try {
      final apps =
          await LedgerApi.channel.invokeListMethod<dynamic>('apps') ?? [];
      if (!mounted) return;
      final selected = snapshot.sources.toSet();
      final saved = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => StatefulBuilder(
              builder:
                  (ctx, update) => AlertDialog(
                    title: const Text('Choose payment apps'),
                    content: SizedBox(
                      width: 400,
                      height: 380,
                      child:
                          apps.isEmpty
                              ? const Text(
                                'No launchable apps found on this device.',
                              )
                              : ListView(
                                children: [
                                  const Text(
                                    'Select only bank and UPI apps you trust. Support depends on their notification wording.',
                                  ),
                                  for (final raw in apps)
                                    CheckboxListTile(
                                      title: Text(raw['name'] as String),
                                      value: selected.contains(raw['package']),
                                      onChanged:
                                          (checked) => update(() {
                                            checked == true
                                                ? selected.add(
                                                  raw['package'] as String,
                                                )
                                                : selected.remove(
                                                  raw['package'],
                                                );
                                          }),
                                    ),
                                ],
                              ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Save'),
                      ),
                    ],
                  ),
            ),
      );
      if (saved == true) {
        await action('settings', {
          'consent': snapshot.consent,
          'sources': selected.toList(),
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load your apps. Try again.')),
        );
      }
    }
  }

  Future<void> edit(Entry? entry, {bool lending = false}) async {
    if (editorOpen) return;
    editorOpen = true;
    final amount = TextEditingController();
    final person = TextEditingController(text: entry?.person ?? '');
    final form = GlobalKey<FormState>();
    var direction = entry?.direction ?? 'debit';
    var kind = entry?.kind ?? (lending ? 'loan' : 'expense');
    var dueDate = entry?.dueDate;
    var repaid = entry?.repaid ?? false;
    var saving = false;
    final possible =
        data?.entries.where((e) => e.id == entry?.duplicateOf).toList() ?? [];
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder:
            (ctx) => StatefulBuilder(
              builder: (ctx, update) {
                final isLent = direction == 'debit' && kind == 'loan';
                Future<void> save(String status) async {
                  if (saving ||
                      (status == 'posted' && direction == 'unknown') ||
                      (status == 'posted' && !form.currentState!.validate())) {
                    return;
                  }
                  update(() => saving = true);
                  final ok = await action(entry == null ? 'add' : 'update', {
                    if (entry != null) 'id': entry.id,
                    if (entry == null) 'amount': parseAmount(amount.text),
                    'direction': direction,
                    'kind': kind,
                    'person': person.text.trim(),
                    'status': status,
                    'dueDate':
                        isLent && dueDate != null ? calendarDate(dueDate!) : '',
                    'repaid': isLent && repaid,
                  });
                  if (!ctx.mounted) return;
                  if (ok) {
                    Navigator.pop(ctx);
                  } else {
                    update(() => saving = false);
                  }
                }

                final kinds =
                    direction == 'unknown'
                        ? ['unclassified']
                        : direction == 'debit'
                        ? ['expense', 'transfer', 'loan']
                        : ['income', 'transfer', 'refund', 'loan'];
                return PopScope(
                  canPop: !saving,
                  child: AlertDialog(
                    title: Text(
                      isLent
                          ? 'Money lent'
                          : entry == null
                          ? 'Add an entry'
                          : direction == 'unknown'
                          ? 'Confirm money direction'
                          : direction == 'debit'
                          ? 'Who did you pay?'
                          : 'Review money received',
                    ),
                    content: SizedBox(
                      width: 420,
                      child: SingleChildScrollView(
                        child: Form(
                          key: form,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SegmentedButton<String>(
                                segments: const [
                                  ButtonSegment(
                                    value: 'debit',
                                    label: Text('Outgoing'),
                                  ),
                                  ButtonSegment(
                                    value: 'credit',
                                    label: Text('Incoming'),
                                  ),
                                ],
                                emptySelectionAllowed: direction == 'unknown',
                                selected:
                                    direction == 'unknown'
                                        ? <String>{}
                                        : {direction},
                                onSelectionChanged:
                                    saving
                                        ? null
                                        : (value) {
                                          if (value.isEmpty) return;
                                          update(() {
                                            direction = value.first;
                                            kind =
                                                direction == 'debit'
                                                    ? 'expense'
                                                    : 'income';
                                          });
                                        },
                              ),
                              if (direction == 'unknown')
                                const Padding(
                                  padding: EdgeInsets.only(top: 12),
                                  child: Text(
                                    'Did you receive this money or send it? Choose Incoming or Outgoing before confirming.',
                                  ),
                                ),
                              const SizedBox(height: 16),
                              if (entry != null) ...[
                                Text(
                                  money(entry.amount),
                                  style: const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${entry.time.day}/${entry.time.month}/${entry.time.year} · ${entry.source}',
                                ),
                                if (entry.status == 'review')
                                  const Padding(
                                    padding: EdgeInsets.only(top: 12),
                                    child: Text(
                                      'Not included in totals yet. Check this payment before confirming.',
                                    ),
                                  ),
                                if (possible.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Text(
                                      'Possible match: ${money(possible.first.amount)} from ${possible.first.source} at ${possible.first.time.hour}:${possible.first.time.minute.toString().padLeft(2, '0')}. '
                                      'Keep this entry only if it is a separate payment; otherwise exclude it.',
                                    ),
                                  ),
                                if (entry.hint.isNotEmpty)
                                  TextButton(
                                    onPressed:
                                        saving
                                            ? null
                                            : () => person.text = entry.hint,
                                    child: Text(
                                      'Use detected name: ${entry.hint}',
                                    ),
                                  ),
                              ] else ...[
                                TextFormField(
                                  controller: amount,
                                  enabled: !saving,
                                  decoration: const InputDecoration(
                                    labelText: 'Amount in INR',
                                    hintText: '250.00',
                                  ),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  validator:
                                      (value) =>
                                          parseAmount(value ?? '') == null
                                              ? 'Enter a positive amount with up to 2 decimal places.'
                                              : null,
                                ),
                              ],
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: person,
                                enabled: !saving,
                                maxLength: 80,
                                textCapitalization: TextCapitalization.words,
                                decoration: InputDecoration(
                                  labelText:
                                      isLent
                                          ? 'Borrower’s name'
                                          : direction == 'debit'
                                          ? 'Person or merchant (optional)'
                                          : 'Person or source (optional)',
                                ),
                                validator:
                                    (value) =>
                                        isLent &&
                                                (value?.trim().isEmpty ?? true)
                                            ? 'Enter who you are lending to.'
                                            : (value?.length ?? 0) > 80
                                            ? 'Use 80 characters or fewer.'
                                            : null,
                              ),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                key: ValueKey(direction),
                                value: kind,
                                decoration: const InputDecoration(
                                  labelText: 'Classification',
                                ),
                                items:
                                    kinds
                                        .map(
                                          (k) => DropdownMenuItem(
                                            value: k,
                                            child: Text(
                                              classificationLabel(k, direction),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                onChanged:
                                    saving
                                        ? null
                                        : (value) =>
                                            update(() => kind = value!),
                              ),
                              if (isLent) ...[
                                const SizedBox(height: 16),
                                FormField<DateTime>(
                                  key: ValueKey(dueDate),
                                  initialValue: dueDate,
                                  validator:
                                      (_) =>
                                          dueDate == null
                                              ? 'Choose an expected repayment date.'
                                              : null,
                                  builder:
                                      (field) => Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          OutlinedButton.icon(
                                            key: const Key('repaymentDate'),
                                            icon: const Icon(
                                              Icons.calendar_month_outlined,
                                            ),
                                            label: Text(
                                              dueDate == null
                                                  ? 'Expected repayment date'
                                                  : 'Expected: ${displayDate(dueDate!)}',
                                            ),
                                            onPressed:
                                                saving
                                                    ? null
                                                    : () async {
                                                      final selected =
                                                          await showDatePicker(
                                                            context: ctx,
                                                            initialDate:
                                                                dueDate ??
                                                                DateTime.now(),
                                                            firstDate: DateTime(
                                                              1900,
                                                            ),
                                                            lastDate: DateTime(
                                                              2100,
                                                              12,
                                                              31,
                                                            ),
                                                            helpText:
                                                                'Expected repayment date',
                                                          );
                                                      if (selected != null &&
                                                          ctx.mounted) {
                                                        update(
                                                          () =>
                                                              dueDate =
                                                                  selected,
                                                        );
                                                      }
                                                    },
                                          ),
                                          if (field.hasError)
                                            Text(
                                              field.errorText!,
                                              style: TextStyle(
                                                color:
                                                    Theme.of(
                                                      ctx,
                                                    ).colorScheme.error,
                                              ),
                                            ),
                                        ],
                                      ),
                                ),
                                SwitchListTile.adaptive(
                                  key: const Key('loanRepaid'),
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Fully repaid'),
                                  subtitle: const Text(
                                    'Turn on only after the full amount has been returned.',
                                  ),
                                  value: repaid,
                                  onChanged:
                                      saving
                                          ? null
                                          : (value) =>
                                              update(() => repaid = value),
                                ),
                                const Text(
                                  'This tracks whether the loan is settled; it does not add an income entry. If a repayment is detected, classify it as Loan / repayment received.',
                                ),
                              ],
                              const SizedBox(height: 12),
                              const Text(
                                'Transfers and loans are tracked separately from income and expenses.',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: saving ? null : () => Navigator.pop(ctx),
                        child: const Text('Later'),
                      ),
                      if (entry != null)
                        TextButton(
                          onPressed: saving ? null : () => save('ignored'),
                          child: const Text('Exclude'),
                        ),
                      FilledButton(
                        onPressed:
                            saving || direction == 'unknown'
                                ? null
                                : () => save('posted'),
                        child: Text(
                          saving
                              ? 'Saving…'
                              : entry?.status == 'review'
                              ? 'Confirm entry'
                              : 'Save',
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
      );
    } finally {
      // Dialog transitions finish before disposing field controllers.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      amount.dispose();
      person.dispose();
      editorOpen = false;
      if (mounted) await refresh();
    }
  }
}
