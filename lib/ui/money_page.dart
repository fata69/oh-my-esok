import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/account.dart';
import '../data/money_transaction.dart';
import '../data/task.dart';
import '../state/money_inbox.dart';
import '../state/money_store.dart';
import 'money_inbox_page.dart';
import '../state/settings_store.dart';
import '../util/format.dart';
import 'amount_privacy.dart';
import '../widget/widget_sync.dart';
import 'action_sheet.dart';
import 'calendar_sheet.dart';
import 'category_icon.dart';
import 'items_sheet.dart';
import 'manage_accounts.dart';
import 'money_icon_catalog.dart';
import 'month_picker.dart';
import 'payday_page.dart';
import 'tab_layout.dart';
import 'motion.dart';
import 'theme.dart';
import 'tx_editor_page.dart';
import 'wallet_deck.dart';

class MoneyPage extends StatefulWidget {
  const MoneyPage({super.key});

  static Future<void> createTransaction(BuildContext context) =>
      _openEditor(context, initialDate: today());

  @override
  State<MoneyPage> createState() => _MoneyPageState();

  static Future<void> _openEditor(
    BuildContext context, {
    MoneyTransaction? transaction,
    DateTime? initialDate,
    bool revealSavedMonth = true,
  }) async {
    final store = context.read<MoneyStore>();
    final saved = await Navigator.of(context).push<String>(
      EsokMotion.route<String>(
        (_) => TxEditorPage(transaction: transaction, initialDate: initialDate),
      ),
    );
    if (saved == null || !context.mounted) return;
    if (revealSavedMonth) await store.setMonth(DateTime.parse(saved));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Tersimpan di ${shortDateTitle(DateTime.parse(saved))}'),
      ),
    );
  }

  static Future<void> openSearchResult(
    BuildContext context,
    MoneyTransaction transaction,
  ) => _showActions(
    context,
    context.read<MoneyStore>(),
    transaction,
    revealSavedMonth: false,
  );

  static Future<void> _showActions(
    BuildContext context,
    MoneyStore store,
    MoneyTransaction transaction, {
    bool revealSavedMonth = true,
  }) async {
    if (transaction.kind == 'adjustment') return;
    final action = await showEsokActionSheet<String>(
      context,
      title: 'Transaksi',
      actions: [
        const EsokSheetAction('edit', 'Ubah', CupertinoIcons.pencil),
        if (!(context.read<SettingsStore?>()?.hideAmounts ?? false) &&
            transaction.detail?.trim().isNotEmpty == true)
          const EsokSheetAction(
            'items',
            'Rincian barang',
            CupertinoIcons.doc_text,
          ),
        const EsokSheetAction(
          'delete',
          'Hapus',
          CupertinoIcons.trash,
          destructive: true,
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    if (action == 'edit') {
      await _openEditor(
        context,
        transaction: transaction,
        revealSavedMonth: revealSavedMonth,
      );
      return;
    }
    if (action == 'items') {
      await showModalBottomSheet<void>(
        context: context,
        sheetAnimationStyle: EsokMotion.presentation(context),
        backgroundColor: Colors.transparent,
        barrierColor: EsokColors.scrim,
        isScrollControlled: true,
        builder: (_) =>
            ItemsSheet(detail: transaction.detail!, total: transaction.amount),
      );
      return;
    }
    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        animationStyle: EsokMotion.presentation(context),
        builder: (dialogContext) => AlertDialog(
          backgroundColor: EsokColors.of(dialogContext).canvas,
          title: const Text('Hapus transaksi?'),
          content: const Text('Transaksi ini akan dihapus permanen.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Hapus'),
            ),
          ],
        ),
      );
      if (confirmed == true) await store.deleteTransaction(transaction.id);
    }
  }
}

enum _LedgerKind {
  all('Semua'),
  income('Pemasukan'),
  expense('Pengeluaran'),
  transfer('Transfer');

  const _LedgerKind(this.label);
  final String label;
}

typedef _LedgerFilter = ({
  _LedgerKind kind,
  bool newestFirst,
  String? accountId,
  String? categoryId,
  DateTime? date,
});

class _MoneyPageState extends State<MoneyPage> {
  static const _LedgerFilter _defaultFilter = (
    kind: _LedgerKind.all,
    newestFirst: true,
    accountId: null,
    categoryId: null,
    date: null,
  );
  static const _uncategorized = '';
  _LedgerFilter _filter = _defaultFilter;
  var _layout = WalletLayout.stack;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final month = Provider.of<MoneyStore>(context).month;
    if (_filter.date case final date?
        when date.year != month.year || date.month != month.month) {
      _filter = (
        kind: _filter.kind,
        newestFirst: _filter.newestFirst,
        accountId: _filter.accountId,
        categoryId: _filter.categoryId,
        date: null,
      );
    }
  }

  Future<void> _editFilter() async {
    final month = context.read<MoneyStore>().month;
    final filter = await showModalBottomSheet<_LedgerFilter>(
      context: context,
      sheetAnimationStyle: EsokMotion.presentation(context),
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _LedgerFilterSheet(initial: _filter, month: month),
    );
    if (mounted && filter != null) setState(() => _filter = filter);
  }

  bool get _hasCriteria =>
      _filter.kind != _LedgerKind.all ||
      _filter.accountId != null ||
      _filter.categoryId != null;

  bool _matches(MoneyTransaction transaction) {
    final kindMatches = switch (_filter.kind) {
      _LedgerKind.all => true,
      _LedgerKind.income => transaction.isIncome,
      _LedgerKind.expense => transaction.isExpense,
      _LedgerKind.transfer => transaction.isTransfer,
    };
    final accountId = _filter.accountId;
    final categoryId = _filter.categoryId;
    return kindMatches &&
        (accountId == null ||
            transaction.accountId == accountId ||
            (transaction.isTransfer && transaction.toAccountId == accountId)) &&
        (categoryId == null ||
            ((transaction.isExpense || transaction.isIncome) &&
                (transaction.categoryId ?? _uncategorized) == categoryId));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<MoneyStore>();
    final grouped = store.monthByDay;
    final dates = grouped.keys.toList()
      ..sort((a, b) => _filter.newestFirst ? b.compareTo(a) : a.compareTo(b));
    final visible = <String, List<MoneyTransaction>>{};
    final selectedDate = _filter.date;
    final selectedDay = selectedDate == null ? null : dateKey(selectedDate);
    for (final date in dates) {
      if (selectedDay != null && date != selectedDay) continue;
      final rows = grouped[date]!.where(_matches).toList();
      if (rows.isNotEmpty) {
        visible[date] = _filter.newestFirst ? rows : rows.reversed.toList();
      }
    }
    final filterActive = _filter != _defaultFilter;
    final filterSummary = [
      if (_filter.kind != _LedgerKind.all) _filter.kind.label,
      if (_filter.accountId case final accountId?) store.accountName(accountId),
      if (_filter.categoryId case final categoryId?)
        store.categoryName(categoryId == _uncategorized ? null : categoryId),
      if (selectedDate != null) shortDateTitle(selectedDate),
      if (!_filter.newestFirst) 'Terlama dulu',
    ].join(' · ');
    final transactions = visible.values.expand((rows) => rows).toList();
    final text = Theme.of(context).textTheme;
    final colors = EsokColors.of(context);
    final settings = context.watch<SettingsStore?>();
    final hidden = settings?.hideAmounts ?? false;
    final layout = settings?.walletLayout ?? _layout;
    final header = <Widget>[
      _BalanceBlock(
        store: store,
        hidden: hidden,
        layout: layout,
        chooseLayout: () async {
          final choice = await showEsokActionSheet<WalletLayout>(
            context,
            title: 'Tampilan dompet',
            actions: [
              for (final mode in WalletLayout.values)
                EsokSheetAction(mode, switch (mode) {
                  WalletLayout.stack => 'Tumpukan',
                  WalletLayout.carousel => 'Carousel',
                  WalletLayout.list => 'Daftar',
                }, mode == layout ? Icons.check_rounded : _layoutIcon(mode)),
            ],
          );
          if (choice == null || !mounted) return;
          if (settings == null) {
            setState(() => _layout = choice);
          } else {
            await settings.setWalletLayout(choice);
          }
        },
      ),
      PaydayOverview(store: store),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Transaksi',
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ApplePressable(
            child: TextButton.icon(
              onPressed: _editFilter,
              style: TextButton.styleFrom(
                foregroundColor: filterActive ? colors.onAction : colors.tint,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                backgroundColor: filterActive
                    ? colors.tint
                    : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(CupertinoIcons.slider_horizontal_3, size: 17),
              label: const Text('Filter'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      if (filterActive)
        Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  '$filterSummary\n${transactions.length} dari ${store.monthCount} transaksi',
                  style: text.bodyMedium,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _filter = _defaultFilter),
              child: const Text('Reset filter'),
            ),
          ],
        ),
      if (transactions.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            grouped.isEmpty
                ? 'Belum ada transaksi bulan ini.'
                : 'Tidak ada transaksi yang cocok dengan filter.',
            style: text.bodyMedium,
          ),
        ),
    ];

    return EsokTabLayout(
      toolbarLeading: EsokMonthHeader(
        month: store.month,
        onPrevious: store.previousMonth,
        onNext: store.nextMonth,
        onSelected: store.setMonth,
      ),
      headerAction: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          EsokToolbarIconButton(
            icon: CupertinoIcons.search,
            tooltip: 'Cari transaksi',
            onTap: () => Navigator.of(context).push<void>(
              EsokMotion.route<void>((_) => const _TransactionSearchPage()),
            ),
          ),
          const SizedBox(width: 8),
          ListenableBuilder(
            listenable: MoneyInbox.instance,
            builder: (context, _) {
              final count = MoneyInbox.instance.pending.length;
              return Badge.count(
                count: count,
                isLabelVisible: count > 0,
                child: EsokToolbarIconButton(
                  icon: CupertinoIcons.tray,
                  tooltip: 'Notifikasi transaksi',
                  onTap: () => MoneyInboxPage.open(context),
                ),
              );
            },
          ),
          if (settings != null) ...[
            const SizedBox(width: 8),
            EsokToolbarIconButton(
              icon: hidden ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
              tooltip: hidden ? 'Tampilkan nominal' : 'Sembunyikan nominal',
              active: hidden,
              onTap: () async {
                await settings.setHideAmounts(!hidden);
                await WidgetSync.push();
              },
            ),
          ],
        ],
      ),
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          EsokTabLayout.gutter,
          12,
          EsokTabLayout.gutter,
          EsokTabLayout.scrollBottomOf(context),
        ),
        itemCount: header.length + transactions.length,
        itemBuilder: (_, index) {
          if (index < header.length) return header[index];
          final row = index - header.length;
          final transaction = transactions[row];
          final date = transaction.date;
          final first = row == 0 || transactions[row - 1].date != date;
          final last =
              row == transactions.length - 1 ||
              transactions[row + 1].date != date;
          return Column(
            key: ValueKey(transaction.id),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (first)
                _DayHeader(
                  date: DateTime.parse(date),
                  net: hidden || _hasCriteria
                      ? null
                      : store.netForDay(visible[date]!),
                ),
              _TransactionRow(
                first: first,
                last: last,
                transaction: transaction,
                store: store,
                onTap: () =>
                    MoneyPage._showActions(context, store, transaction),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TransactionSearchPage extends StatefulWidget {
  const _TransactionSearchPage();

  @override
  State<_TransactionSearchPage> createState() => _TransactionSearchPageState();
}

class _TransactionSearchPageState extends State<_TransactionSearchPage> {
  final _search = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<MoneyStore>();
    final colors = EsokColors.of(context);
    final text = Theme.of(context).textTheme;
    final query = _search.text.trim();
    final results = store.searchTransactions(query);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cari transaksi'),
        centerTitle: true,
        backgroundColor: colors.canvas,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: EsokTabLayout.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 4),
              TextField(
                controller: _search,
                focusNode: _focus,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Catatan, kategori, atau dompet',
                  prefixIcon: const Icon(Icons.search, size: 22),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          onPressed: () {
                            setState(_search.clear);
                            _focus.requestFocus();
                          },
                          icon: const Icon(Icons.close, size: 20),
                        ),
                  filled: true,
                  fillColor: colors.control,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: colors.outline),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 2),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    query.isEmpty
                        ? 'Cari di semua bulan.'
                        : '${results.length} transaksi · Semua bulan',
                    style: text.bodyMedium,
                  ),
                ),
              ),
              if (query.isNotEmpty && results.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(
                    'Tidak ada transaksi yang cocok.',
                    style: text.bodyLarge,
                  ),
                ),
              if (results.isNotEmpty)
                Expanded(
                  child: ListView.builder(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: results.length,
                    itemBuilder: (_, index) {
                      final transaction = results[index];
                      final first =
                          index == 0 ||
                          results[index - 1].date != transaction.date;
                      final last =
                          index == results.length - 1 ||
                          results[index + 1].date != transaction.date;
                      final date = first
                          ? DateTime.tryParse(transaction.date)
                          : null;

                      return Column(
                        key: ValueKey(transaction.id),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (first)
                            _DayHeader(date: date, net: null, showYear: true),
                          _TransactionRow(
                            first: first,
                            last: last,
                            transaction: transaction,
                            store: store,
                            onTap: () {
                              _focus.unfocus();
                              MoneyPage._showActions(
                                context,
                                store,
                                transaction,
                                revealSavedMonth: false,
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LedgerFilterSheet extends StatefulWidget {
  const _LedgerFilterSheet({required this.initial, required this.month});

  final _LedgerFilter initial;
  final DateTime month;

  @override
  State<_LedgerFilterSheet> createState() => _LedgerFilterSheetState();
}

class _LedgerFilterSheetState extends State<_LedgerFilterSheet> {
  late _LedgerKind _kind = widget.initial.kind;
  late bool _newestFirst = widget.initial.newestFirst;
  late String? _accountId = widget.initial.accountId;
  late String? _categoryId = widget.initial.categoryId;
  late DateTime? _date = widget.initial.date;

  _LedgerFilter get _draft => (
    kind: _kind,
    newestFirst: _newestFirst,
    accountId: _accountId,
    categoryId: _categoryId,
    date: _date,
  );

  void _reset() => setState(() {
    _kind = _LedgerKind.all;
    _newestFirst = true;
    _accountId = null;
    _categoryId = null;
    _date = null;
  });

  Future<void> _pickDate() async {
    final now = today();
    final month = widget.month;
    final first = DateTime(month.year, month.month);
    final last = DateTime(month.year, month.month + 1, 0);
    final initialDate =
        _date ?? (!now.isBefore(first) && !now.isAfter(last) ? now : first);
    final picked = await showEsokPickerSheet<DateTime>(
      context,
      builder: (_) => CalendarSheet(
        initialDate: initialDate,
        lockToInitialMonth: true,
        showAgenda: false,
        title: 'Pilih tanggal transaksi',
      ),
    );
    if (!mounted || picked == null) return;
    setState(() => _date = dateOnly(picked));
  }

  void _selectKind(_LedgerKind kind, MoneyStore store) => setState(() {
    _kind = kind;
    if (kind == _LedgerKind.transfer ||
        (_categoryId != _MoneyPageState._uncategorized &&
            kind != _LedgerKind.all &&
            !store.categories.any(
              (category) =>
                  category.id == _categoryId && category.kind == kind.name,
            ))) {
      _categoryId = null;
    }
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final store = context.watch<MoneyStore>();
    final selectedDate = _date;
    final accounts = {
      for (final account in store.accounts)
        account.id: account.archived ? '${account.name} (arsip)' : account.name,
    };
    final categories = {
      _MoneyPageState._uncategorized: 'Tanpa kategori',
      for (final category in store.categories)
        if (_kind == _LedgerKind.all || category.kind == _kind.name)
          category.id: category.archived
              ? '${category.name} (arsip)'
              : category.name,
    };

    Widget choices<T>(
      List<(T, String)> options,
      T value,
      ValueChanged<T> onTap,
    ) => Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final (option, label) in options)
          ChoiceChip(
            label: Text(label),
            selected: value == option,
            onSelected: (_) => onTap(option),
          ),
      ],
    );

    Widget picker(
      String label,
      String allLabel,
      Map<String, String> options,
      String? value,
      ValueChanged<String?> onChanged,
    ) {
      return InputDecorator(
        decoration: InputDecoration(labelText: label, isDense: true),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            key: ValueKey(label),
            value: value,
            hint: Text(allLabel),
            style: text.bodyLarge,
            isExpanded: true,
            menuMaxHeight: 320,
            items: [
              DropdownMenuItem<String>(child: Text(allLabel)),
              if (value != null && !options.containsKey(value))
                DropdownMenuItem(value: value, child: Text('$label lama')),
              for (final entry in options.entries)
                DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: onChanged,
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Filter transaksi', style: text.titleLarge),
                  const SizedBox(height: 5),
                  Text(
                    'Riwayat ${monthTitle(widget.month)}. Saldo tetap sama.',
                    style: text.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  Text('Tanggal transaksi', style: text.bodyMedium),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(
                            Icons.calendar_today_outlined,
                            size: 17,
                          ),
                          label: Text(
                            selectedDate == null
                                ? 'Sepanjang bulan'
                                : dateTitle(selectedDate),
                          ),
                          style: OutlinedButton.styleFrom(
                            alignment: AlignmentDirectional.centerStart,
                            minimumSize: const Size(48, 48),
                          ),
                        ),
                      ),
                      if (_date != null)
                        IconButton(
                          tooltip: 'Hapus filter tanggal',
                          onPressed: () => setState(() => _date = null),
                          icon: const Icon(Icons.close_rounded),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text('Jenis transaksi', style: text.bodyMedium),
                  choices(
                    [for (final kind in _LedgerKind.values) (kind, kind.label)],
                    _kind,
                    (kind) => _selectKind(kind, store),
                  ),
                  const SizedBox(height: 14),
                  picker(
                    'Dompet',
                    'Semua dompet',
                    accounts,
                    _accountId,
                    (id) => setState(() => _accountId = id),
                  ),
                  if (_kind != _LedgerKind.transfer) ...[
                    const SizedBox(height: 12),
                    picker(
                      'Kategori',
                      'Semua kategori',
                      categories,
                      _categoryId,
                      (id) => setState(() => _categoryId = id),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text('Urutkan', style: text.bodyMedium),
                  choices(
                    const [(true, 'Terbaru dulu'), (false, 'Terlama dulu')],
                    _newestFirst,
                    (newestFirst) => setState(() => _newestFirst = newestFirst),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: Row(
              children: [
                if (_draft != _MoneyPageState._defaultFilter) ...[
                  Flexible(
                    child: TextButton(
                      onPressed: _reset,
                      child: const Text('Reset filter'),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, _draft),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('Terapkan'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

IconData _layoutIcon(WalletLayout layout) => switch (layout) {
  WalletLayout.stack => Icons.layers_outlined,
  WalletLayout.carousel => Icons.view_carousel_outlined,
  WalletLayout.list => Icons.format_list_bulleted_rounded,
};

class _BalanceBlock extends StatelessWidget {
  const _BalanceBlock({
    required this.store,
    required this.hidden,
    required this.layout,
    required this.chooseLayout,
  });
  final WalletLayout layout;
  final VoidCallback chooseLayout;

  final MoneyStore store;
  final bool hidden;

  String _flowAmount(int value) {
    if (hidden) return '••••••';
    final sign = value < 0 ? '−' : (value > 0 ? '+' : '');
    return '$sign${rupiahText(value.abs())}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = EsokColors.of(context);
    final brightness = Theme.of(context).brightness;
    final incomeInk = EsokColors.incomeInk(brightness);
    final expenseInk = EsokColors.expenseInk(brightness);
    final total = store.totalBalance;
    final totalColor = !hidden && total < 0 ? colors.negative : colors.ink;
    final accounts = store.activeAccounts;
    final allOpeningZero = accounts.every(
      (account) => account.openingBalance == 0,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Saldo dompet aktif',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 5),
        Text(
          hidden ? '••••••' : numberText(total),
          style: TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.w700,
            height: 1.1,
            letterSpacing: -0.9,
            color: totalColor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Arus kas · ${monthTitle(store.month)}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 18,
          runSpacing: 4,
          children: [
            _flow(
              'Masuk',
              _flowAmount(store.monthIncome),
              Icons.south_west_rounded,
              incomeInk,
              colors.muted,
            ),
            _flow(
              'Keluar',
              _flowAmount(-store.monthExpense),
              Icons.north_east_rounded,
              expenseInk,
              colors.muted,
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Dompet',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            if (accounts.isNotEmpty)
              IconButton(
                tooltip: 'Tampilan dompet',
                onPressed: chooseLayout,
                icon: Icon(_layoutIcon(layout), size: 21),
              ),
            Flexible(
              flex: 2,
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  EsokMotion.route<void>((_) => const ManageAccountsPage()),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: colors.tint,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                child: const Text('Kelola dompet', textAlign: TextAlign.end),
              ),
            ),
          ],
        ),
        if (accounts.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Belum ada dompet.',
              style: TextStyle(fontSize: 12, color: colors.muted),
            ),
          )
        else if (layout == WalletLayout.stack)
          WalletStack(accounts: accounts, store: store, hidden: hidden)
        else if (layout == WalletLayout.carousel)
          WalletDeck(
            key: ValueKey(accounts.length == 1),
            accounts: accounts,
            store: store,
            hidden: hidden,
          )
        else
          EsokContentGroup(
            children: [
              for (final (index, account) in accounts.indexed) ...[
                if (index > 0)
                  const Divider(height: 1, indent: 52, endIndent: 12),
                _AccountBalanceRow(
                  account: account,
                  balance: store.balanceForAccount(account.id),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ManageAccountsPage(),
                    ),
                  ),
                ),
              ],
            ],
          ),
        if (allOpeningZero && total < 0)
          GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ManageAccountsPage(),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Atur dana awal di Kelola dompet agar saldo sesuai.',
                style: TextStyle(fontSize: 11, color: colors.accent),
              ),
            ),
          ),
      ],
    );
  }

  Widget _flow(
    String label,
    String amount,
    IconData icon,
    Color ink,
    Color muted,
  ) {
    return Text.rich(
      TextSpan(
        style: TextStyle(fontSize: 12.5, color: muted),
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: Icon(icon, size: 14, color: ink),
            ),
          ),
          TextSpan(text: '$label '),
          TextSpan(
            text: amount,
            style: TextStyle(fontWeight: FontWeight.w600, color: ink),
          ),
        ],
      ),
    );
  }
}

class _AccountBalanceRow extends StatelessWidget {
  const _AccountBalanceRow({
    required this.account,
    required this.balance,
    required this.onTap,
  });

  final Account account;
  final int balance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = EsokColors.of(context);
    final color = balance < 0 ? colors.negative : colors.ink;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: _LedgerColumns(
          details: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: colors.soft,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: WalletIconView(account: account, size: 16),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.name,
                      style: TextStyle(
                        fontSize: 15,
                        color: colors.ink,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      accountTypeLabel(account.type),
                      style: TextStyle(fontSize: 11.5, color: colors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          amount: Text(
            context.amountsHidden ? context.maskedAmount : numberText(balance),
            style: TextStyle(
              fontSize: 14,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.date,
    required this.net,
    this.showYear = false,
  });

  final DateTime? date;
  final int? net;
  final bool showYear;

  @override
  Widget build(BuildContext context) {
    final colors = EsokColors.of(context);
    final day = date;
    final label = day == null
        ? 'Tanggal tidak tersedia'
        : '${moneyDayLabel(day)}${showYear ? ' ${day.year}' : ''}';
    final amount = net;
    final color = (amount ?? 0) < 0
        ? colors.negative
        : (amount ?? 0) > 0
        ? colors.positive
        : colors.muted;
    return Padding(
      padding: const EdgeInsets.only(top: 13, bottom: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          if (amount != null)
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: Text(
                  signedNumberText(amount),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({
    required this.first,
    required this.last,
    required this.transaction,
    required this.store,
    required this.onTap,
  });

  final bool first;
  final bool last;
  final MoneyTransaction transaction;
  final MoneyStore store;
  final VoidCallback onTap;

  bool get _isAdjustment => transaction.kind == 'adjustment';

  String get _title {
    final note = transaction.note?.trim();
    if (note != null && note.isNotEmpty) return note;
    if (transaction.isTransfer) return 'Pindah';
    if (_isAdjustment) return 'Koreksi saldo';
    return store.categoryName(transaction.categoryId);
  }

  String get _subtitle {
    if (transaction.isTransfer) {
      return '${store.accountName(transaction.accountId)} → '
          '${store.accountName(transaction.toAccountId)}';
    }
    if (_isAdjustment) {
      return '${store.accountName(transaction.accountId)} · Penyesuaian';
    }
    return '${store.categoryName(transaction.categoryId)} · '
        '${store.accountName(transaction.accountId)}'
        '${store.isBillPayment(transaction.id) ? ' · Tagihan terhubung' : ''}';
  }

  String get _amount {
    if (transaction.isTransfer) return numberText(transaction.amount);
    final effect = transaction.isExpense
        ? -transaction.amount
        : transaction.amount;
    final sign = effect < 0
        ? '−'
        : effect > 0
        ? '+'
        : '';
    return '$sign${numberText(effect.abs())}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = EsokColors.of(context);
    final brightness = Theme.of(context).brightness;
    final amountColor = transaction.isTransfer || _isAdjustment
        ? colors.inkSoft
        : transaction.isIncome
        ? EsokColors.incomeInk(brightness)
        : EsokColors.expenseInk(brightness);
    final iconColor = transaction.isIncome
        ? EsokColors.incomeInk(brightness)
        : transaction.isExpense
        ? EsokColors.expenseInk(brightness)
        : colors.muted;
    final category = transaction.isTransfer || _isAdjustment
        ? null
        : store.categories
              .where((item) => item.id == transaction.categoryId)
              .firstOrNull;
    final row = InkWell(
      onTap: _isAdjustment ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: _LedgerColumns(
          details: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: colors.soft,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: category != null
                    ? CategoryIconView(category: category, size: 16)
                    : Icon(
                        transaction.isTransfer
                            ? Icons.swap_horiz_rounded
                            : _isAdjustment
                            ? Icons.tune_rounded
                            : transaction.isIncome
                            ? Icons.south_west_rounded
                            : Icons.north_east_rounded,
                        size: 16,
                        color: iconColor,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        color: colors.ink,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: colors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          amount: Text(
            context.amountsHidden ? context.maskedAmount : _amount,
            style: TextStyle(
              fontSize: 14,
              color: amountColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
    return EsokGroupedRow(
      first: first,
      last: last,
      child: Column(
        children: [
          if (!first) const Divider(height: 1, indent: 54, endIndent: 12),
          row,
        ],
      ),
    );
  }
}

class _LedgerColumns extends StatelessWidget {
  const _LedgerColumns({required this.details, required this.amount});

  final Widget details;
  final Widget amount;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 240 * scale) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              details,
              const SizedBox(height: 4),
              Align(alignment: AlignmentDirectional.centerEnd, child: amount),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: details),
            const SizedBox(width: 10),
            amount,
          ],
        );
      },
    );
  }
}
