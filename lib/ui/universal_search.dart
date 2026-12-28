import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/task.dart';
import '../state/task_store.dart';
import '../state/money_store.dart';
import '../util/format.dart';
import 'theme.dart';
import 'amount_privacy.dart';

class UniversalSearch extends StatefulWidget {
  const UniversalSearch({super.key});
  @override
  State<UniversalSearch> createState() => _UniversalSearchState();
}

class _UniversalSearchState extends State<UniversalSearch> {
  late Future<List<Task>> agenda = context.read<TaskStore>().searchableAgenda();
  String query = '';
  final input = TextEditingController();

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TaskStore>();
    final money = context.watch<MoneyStore>();
    final words = query.toLowerCase().split(RegExp(r'\s+'));
    bool matches(String content) => words.every(content.toLowerCase().contains);
    return Scaffold(
      appBar: AppBar(title: const Text('Cari semua')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                autofocus: true,
                controller: input,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Agenda, catatan, transaksi',
                  filled: true,
                  fillColor: EsokColors.of(context).surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: input.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          onPressed: () => setState(() {
                            input.clear();
                            query = '';
                          }),
                          icon: const Icon(Icons.close),
                        ),
                ),
                onChanged: (value) => setState(() => query = value.trim()),
              ),
            ),
            if (query.isNotEmpty)
              Expanded(
                child: FutureBuilder<List<Task>>(
                  future: agenda,
                  builder: (context, snapshot) {
                    final events = (snapshot.data ?? const <Task>[])
                        .where(
                          (t) => matches(
                            '${t.title} ${t.notes ?? ''} ${t.scheduledDate}',
                          ),
                        )
                        .toList();
                    final notes = tasks.notes
                        .where((n) => matches('${n.title} ${n.body}'))
                        .toList();
                    final transactions = money
                        .searchTransactions(query)
                        .where((t) => t.isExpense || t.isIncome || t.isTransfer)
                        .toList();
                    Widget row(
                      Object item,
                      String title,
                      String detail,
                      IconData icon,
                    ) => ListTile(
                      leading: DecoratedBox(
                        decoration: BoxDecoration(
                          color: EsokColors.of(context).surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Icon(icon, size: 20),
                        ),
                      ),
                      title: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => Navigator.pop(context, item),
                    );
                    Widget section(
                      String title,
                      int count,
                      IndexedWidgetBuilder build,
                    ) => SliverMainAxisGroup(
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
                            child: Text(
                              '$title · $count',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ),
                        SliverList.builder(
                          itemCount: count,
                          itemBuilder: build,
                        ),
                      ],
                    );
                    return CustomScrollView(
                      key: ValueKey(query),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        if (snapshot.hasError)
                          SliverToBoxAdapter(
                            child: TextButton(
                              onPressed: () => setState(
                                () => agenda = tasks.searchableAgenda(),
                              ),
                              child: const Text('Muat ulang agenda'),
                            ),
                          ),
                        if (snapshot.connectionState != ConnectionState.done)
                          const SliverToBoxAdapter(
                            child: LinearProgressIndicator(),
                          ),
                        if (events.isNotEmpty)
                          section('Agenda', events.length, (_, i) {
                            final t = events[i];
                            return row(
                              t,
                              t.title,
                              [
                                '${shortDateTitle(t.date)} ${t.date.year}',
                                if (t.scheduledTime != null)
                                  timeText(t.scheduledTime),
                                if (t.isRecurring) 'Berulang',
                              ].join(' · '),
                              t.isDone
                                  ? Icons.check_circle_outline
                                  : Icons.event_outlined,
                            );
                          }),
                        if (notes.isNotEmpty)
                          section('Catatan', notes.length, (_, i) {
                            final n = notes[i];
                            return row(n, n.displayTitle, n.body, Icons.notes);
                          }),
                        if (transactions.isNotEmpty)
                          section('Transaksi', transactions.length, (
                            context,
                            i,
                          ) {
                            final t = transactions[i];
                            return row(
                              t,
                              t.note ??
                                  (t.isTransfer
                                      ? 'Transfer'
                                      : money.categoryName(t.categoryId)),
                              [
                                '${shortDateTitle(DateTime.parse(t.date))} ${t.date.substring(0, 4)}',
                                money.accountName(t.accountId),
                                if (t.isTransfer)
                                  '→ ${money.accountName(t.toAccountId)}',
                                '${t.isExpense
                                    ? 'Keluar'
                                    : t.isIncome
                                    ? 'Masuk'
                                    : 'Pindah'} ${context.money(t.amount)}',
                              ].join(' · '),
                              Icons.receipt_long_outlined,
                            );
                          }),
                        if (snapshot.hasData &&
                            events.isEmpty &&
                            notes.isEmpty &&
                            transactions.isEmpty)
                          const SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: Text('Tidak ada hasil yang cocok.'),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
