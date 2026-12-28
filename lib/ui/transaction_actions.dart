import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/money_transaction.dart';
import '../state/money_store.dart';
import '../state/settings_store.dart';
import '../util/format.dart';
import 'action_sheet.dart';
import 'items_sheet.dart';
import 'motion.dart';
import 'swipe_actions.dart';
import 'theme.dart';
import 'tx_editor_page.dart';

abstract final class TransactionActions {
  static Widget swipe(
    BuildContext context,
    MoneyStore store,
    MoneyTransaction transaction, {
    required Widget child,
    bool revealSavedMonth = true,
  }) {
    if (transaction.kind == 'adjustment') return child;
    void run(String command) {
      FocusScope.of(context).unfocus();
      show(
        context,
        store,
        transaction,
        revealSavedMonth: revealSavedMonth,
        command: command,
      );
    }

    return SwipeActions(
      key: ValueKey('swipe-${transaction.id}'),
      actions: [
        RowAction('Ubah transaksi', Icons.edit_outlined, () => run('edit')),
        RowAction(
          'Hapus transaksi',
          Icons.delete_outline_rounded,
          () => run('delete'),
          destructive: true,
        ),
      ],
      child: child,
    );
  }

  static Future<void> openEditor(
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

  static Future<void> show(
    BuildContext context,
    MoneyStore store,
    MoneyTransaction transaction, {
    bool revealSavedMonth = true,
    String? command,
  }) async {
    if (transaction.kind == 'adjustment') return;
    final action =
        command ??
        await showEsokActionSheet<String>(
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
      await openEditor(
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
