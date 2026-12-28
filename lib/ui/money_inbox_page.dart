import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/money_inbox.dart';
import '../state/money_store.dart';
import '../util/format.dart';
import 'amount_privacy.dart';
import 'motion.dart';
import 'tab_layout.dart';
import 'theme.dart';
import 'tx_editor_page.dart';

class MoneyInboxPage extends StatefulWidget {
  const MoneyInboxPage({super.key});
  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(EsokMotion.route<void>((_) => const MoneyInboxPage()));

  @override
  State<MoneyInboxPage> createState() => _MoneyInboxPageState();
}

class _MoneyInboxPageState extends State<MoneyInboxPage> {
  String _search = '';
  Future<void> _choose(BuildContext context, String source) async {
    final inbox = MoneyInbox.instance;
    final store = context.read<MoneyStore>();
    final accounts = store.activeAccounts;
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      sheetAnimationStyle: EsokMotion.presentation(context),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(source, style: Theme.of(ctx).textTheme.titleLarge),
              subtitle: Text(
                source == 'Gmail'
                    ? 'Hanya cuplikan notifikasi baru. Selalu periksa pengirim dan nominal sebelum menyimpan.'
                    : 'Pilih satu dompet untuk simpan otomatis. Kalau ada beberapa rekening atau kantong, pilih Periksa dulu.',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.block_outlined),
              title: const Text('Nonaktif'),
              subtitle: const Text('Hapus antrean dari sumber ini'),
              onTap: () => Navigator.pop(ctx, 'off'),
            ),
            ListTile(
              leading: const Icon(Icons.inbox_outlined),
              title: const Text('Periksa dulu'),
              onTap: () => Navigator.pop(ctx, ''),
            ),
            if (source != 'Gmail')
              for (final account in accounts)
                ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: Text(account.name),
                  subtitle: const Text('Simpan otomatis'),
                  onTap: () => Navigator.pop(ctx, account.id),
                ),
          ],
        ),
      ),
    );
    if (choice != null) {
      await inbox.configure(source, choice == 'off' ? null : choice);
    }
  }

  Future<void> _review(BuildContext context, MoneyNotice notice) async {
    final inbox = MoneyInbox.instance;
    final match = inbox.matches[notice.id];
    if (match != null) {
      final a = match.notice, b = match.other;
      final from = a.kind == 'expense' ? a : b, to = a.kind == 'income' ? a : b;
      final store = context.read<MoneyStore>();
      final amount = context.amountsHidden ? '••••••' : rupiahText(a.amount);
      final answer = await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  '${store.accountName(from.wallet)} → ${store.accountName(to.wallet)}',
                ),
                subtitle: Text('$amount · ${timeText(from.draft.time)}'),
              ),
              ListTile(
                leading: const Icon(Icons.swap_horiz_rounded),
                title: Text(
                  match.posted
                      ? 'Ubah catatan menjadi transfer'
                      : 'Catat sebagai satu transfer',
                ),
                onTap: () => Navigator.pop(ctx, true),
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Periksa transaksi ini saja'),
                onTap: () => Navigator.pop(ctx, false),
              ),
            ],
          ),
        ),
      );
      if (answer == null || !context.mounted) return;
      if (answer) {
        await inbox.confirmTransfer(match);
        return;
      }
    }
    final saved = await Navigator.of(context).push<String>(
      EsokMotion.route<String>((_) => TxEditorPage(suggestion: notice.draft)),
    );
    if (saved != null) await MoneyInbox.instance.finish(notice.id);
  }

  @override
  Widget build(BuildContext context) {
    final inbox = MoneyInbox.instance;
    final store = context.watch<MoneyStore>();
    final colors = EsokColors.of(context);
    final text = Theme.of(context).textTheme;
    final hidden = context.amountsHidden;
    final recent = store.recentImports.take(10).toList();
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Notifikasi transaksi')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: inbox,
          builder: (context, _) {
            final enabled = inbox.sources.values.any((v) => v != null);
            final matches =
                inbox.sources.entries
                    .where(
                      (e) =>
                          e.key.toLowerCase().contains(_search) ||
                          (e.key == 'BRImo' && _search == 'bri') ||
                          (e.key == 'bale by BTN' && _search == 'btn'),
                    )
                    .toList()
                  ..sort((a, b) {
                    int rank(MapEntry<String, String?> e) => e.value != null
                        ? 0
                        : e.key == 'Gmail'
                        ? 1
                        : 2;
                    return rank(a) == rank(b)
                        ? a.key.toLowerCase().compareTo(b.key.toLowerCase())
                        : rank(a).compareTo(rank(b));
                  });
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
              children: [
                if (inbox.failed)
                  ListTile(
                    title: const Text('Akses notifikasi belum tersedia'),
                    trailing: TextButton(
                      onPressed: inbox.refresh,
                      child: const Text('Coba lagi'),
                    ),
                  ),
                if (inbox.pending.isNotEmpty) ...[
                  Text(
                    'Perlu dicek · ${inbox.pending.length}',
                    style: text.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  EsokContentGroup(
                    children: [
                      for (final row in inbox.pending)
                        ListTile(
                          title: Text(
                            '${row.notice.source}  ·  ${hidden ? "••••••" : "${row.notice.kind == 'income' ? '+' : '−'}${rupiahText(row.notice.amount)}"}',
                          ),
                          subtitle: Text(
                            '${shortDateTitle(row.notice.at)} · ${timeText(row.notice.draft.time)}\n${row.reason}',
                          ),
                          isThreeLine: true,
                          onTap: () => _review(context, row.notice),
                          trailing: IconButton(
                            icon: const Icon(Icons.close_rounded),
                            tooltip: 'Abaikan',
                            onPressed: () => inbox.finish(row.notice.id),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                ],
                if (recent.isNotEmpty) ...[
                  EsokContentGroup(
                    children: [
                      ExpansionTile(
                        title: const Text('Tersimpan otomatis'),
                        shape: const Border(),
                        collapsedShape: const Border(),
                        children: [
                          for (final tx in recent)
                            ListTile(
                              title: Text(
                                hidden
                                    ? '••••••'
                                    : '${tx.isExpense ? '−' : '+'}${rupiahText(tx.amount)}',
                              ),
                              subtitle: Text(
                                '${store.accountName(tx.accountId)} · ${shortDateTitle(DateTime.parse(tx.date))} ${timeText(tx.time)}',
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.undo_rounded),
                                tooltip: 'Urungkan impor',
                                onPressed: () async {
                                  final ok = await inbox.undoImport(tx.id);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ok ? 'Impor diurungkan' : 'Cek riwayat transaksi. Impor tidak bisa diurungkan.',
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                ],
                Text('Sumber transaksi', style: text.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'Android memberi akses ke semua notifikasi, termasuk informasi sensitif. Oh My Esok hanya memproses sumber yang kamu pilih, di perangkat ini. Isi pesan tidak disimpan.',
                  style: text.bodyMedium,
                ),
                const SizedBox(height: 14),
                if (!inbox.granted)
                  FilledButton(
                    onPressed: enabled ? inbox.settings : null,
                    child: Text(
                      enabled
                          ? 'Izinkan akses notifikasi'
                          : 'Pilih sumber dulu',
                    ),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: inbox.settings,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Kelola izin Android'),
                  ),
                const SizedBox(height: 10),
                Text(
                  'Kategori mengikuti pilihanmu untuk merchant yang sama. Gmail, transfer, dan kemungkinan duplikat perlu dicek.',
                  style: text.bodySmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Antrean lokal memuat 100 notifikasi terakhir selama 7 hari. Data transaksi yang disimpan ikut cadangan biasa.',
                  style: text.bodySmall,
                ),
                if (enabled)
                  TextButton(
                    onPressed: inbox.clear,
                    child: const Text('Matikan semua dan kosongkan antrean'),
                  ),
                const SizedBox(height: 14),
                TextField(
                  onChanged: (value) =>
                      setState(() => _search = value.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Cari aplikasi atau bank',
                  ),
                ),
                const SizedBox(height: 12),
                if (matches.isEmpty) const Text('Sumber tidak ditemukan'),
                EsokContentGroup(
                  children: [
                    for (final entry in matches)
                      ListTile(
                        leading: Icon(
                          entry.key == 'Gmail'
                              ? Icons.mail_outline_rounded
                              : const {
                                  'DANA',
                                  'ShopeePay',
                                  'GoPay',
                                  'OVO',
                                  'LinkAja',
                                  'i.saku',
                                }.contains(entry.key)
                              ? Icons.account_balance_wallet_outlined
                              : Icons.account_balance_outlined,
                          color: entry.value == null
                              ? colors.muted
                              : colors.tint,
                        ),
                        title: Text(entry.key),
                        subtitle: Text(switch (entry.value) {
                          null => 'Nonaktif',
                          '' => 'Periksa dulu',
                          final id
                              when store.activeAccounts.any(
                                (a) => a.id == id,
                              ) =>
                            'Otomatis · ${store.accountName(id)}',
                          _ => 'Pilih ulang dompet',
                        }),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _choose(context, entry.key),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            );
          },
        ),
      ),
    );
  }
}
