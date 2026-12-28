import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback, EventChannel;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/account.dart';
import '../state/money_store.dart';
import '../state/settings_store.dart';
import '../util/format.dart';
import '../widget/widget_sync.dart';
import 'amount_privacy.dart';
import 'motion.dart';
import 'money_icon_catalog.dart';
import 'theme.dart';
import 'tx_editor_page.dart';
import 'transaction_actions.dart';
import 'wallet_surface.dart';

import 'wallet_print.dart';
export 'wallet_print.dart' show WalletArt;

part 'wallet_personalization.dart';
part 'wallet_stack.dart';
part 'wallet_inspection.dart';

class _WalletFrame extends StatelessWidget {
  const _WalletFrame({required this.child, this.carousel = false});
  final Widget child;
  final bool carousel;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    widthFactor: carousel ? 1 : .90,
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: carousel ? 420 : 376),
        child: child,
      ),
    ),
  );
}

class WalletDeck extends StatefulWidget {
  const WalletDeck({
    super.key,
    required this.accounts,
    required this.store,
    required this.hidden,
  });
  final List<Account> accounts;
  final MoneyStore store;
  final bool hidden;
  @override
  State<WalletDeck> createState() => _WalletDeckState();
}

class _WalletDeckState extends State<WalletDeck> {
  late final _controller = PageController(
    viewportFraction: widget.accounts.length == 1 ? 1 : .92,
    keepPage: false,
  );
  int _index = 0;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = EsokMotion.reduced(context);
    final colors = EsokColors.of(context);
    final count = widget.accounts.length;
    final page = math.min(_index, count - 1);
    void go(int index) {
      if (reduced) {
        _controller.jumpToPage(index);
      } else {
        _controller.animateToPage(
          index,
          duration: const Duration(milliseconds: 420),
          curve: EsokMotion.settle,
        );
      }
    }

    return Column(
      children: [
        _WalletFrame(
          carousel: count > 1,
          child: LayoutBuilder(
            builder: (context, box) {
              final width =
                  box.maxWidth * _controller.viewportFraction -
                  (count == 1 ? 0 : 10);
              return SizedBox(
                height: width / WalletSize.aspect,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: count,
                  padEnds: false,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) {
                    final account = widget.accounts[i];
                    final finish = _finish(context, account);
                    final balance = widget.store.balanceForAccount(account.id);
                    void open() => Navigator.of(context).push(
                      EsokMotion.route<void>(
                        (_) => _WalletActivity(account: account),
                      ),
                    );
                    return Padding(
                      padding: EdgeInsets.only(right: count == 1 ? 0 : 10),
                      child: Semantics(
                        button: true,
                        label:
                            '${account.name}, dompet ${i + 1} dari $count, ${widget.hidden ? "saldo disembunyikan" : rupiahText(balance)}',
                        onTap: open,
                        excludeSemantics: true,
                        child: GestureDetector(
                          onTap: open,
                          child: ApplePressable(
                            scale: .975,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: reduced ? 1 : 0, end: 1),
                              duration: reduced
                                  ? Duration.zero
                                  : const Duration(milliseconds: 580),
                              curve: EsokMotion.settle,
                              builder: (context, enter, _) => AnimatedBuilder(
                                animation: _controller,
                                builder: (context, _) {
                                  final delta = reduced
                                      ? 0.0
                                      : ((_controller.hasClients &&
                                                        _controller
                                                            .position
                                                            .hasContentDimensions
                                                    ? _controller.page
                                                    : null) ??
                                                page.toDouble()) -
                                            i;
                                  final lastGap =
                                      1 / _controller.viewportFraction - 1;
                                  final t =
                                      (i == count - 1 && !reduced
                                              ? (delta + lastGap) /
                                                    (1 - lastGap)
                                              : delta)
                                          .clamp(-1.0, 1.0);
                                  return _walletHero(
                                    account,
                                    reduced,
                                    WalletSurface(
                                      finish: finish,
                                      tilt: Offset(
                                        t * (1 - t.abs()) * 1.45,
                                        (1 - enter) * .38,
                                      ),
                                      child: _CardFace(
                                        account: account,
                                        balance: balance,
                                        hidden: widget.hidden,
                                        shift: t + .6 * (1 - enter),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
        if (count > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: page == 0 ? null : () => go(page - 1),
                tooltip: 'Dompet sebelumnya',
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
              ),
              if (count <= 7)
                for (int i = 0; i < count; i++)
                  AnimatedContainer(
                    duration: reduced ? Duration.zero : EsokMotion.feedback,
                    width: i == page ? 20 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == page
                          ? colors.ink
                          : colors.muted.withValues(alpha: .36),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  )
              else
                Text('${page + 1} / $count'),
              IconButton(
                onPressed: page == count - 1 ? null : () => go(page + 1),
                tooltip: 'Dompet berikutnya',
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
              ),
            ],
          ),
      ],
    );
  }
}

// The hero bounds stay axis-aligned. Its contents retain the card's depth,
// light and aspect ratio while moving between inspection and activity.
Widget _walletHero(Account account, bool reduced, WalletSurface surface) {
  if (reduced) return surface;
  return Hero(
    tag: 'wallet-${account.id}',
    transitionOnUserGestures: true,
    createRectTween: (from, to) => RectTween(begin: from, end: to),
    flightShuttleBuilder: (_, animation, direction, from, to) {
      final start = (from.widget as Hero).child as WalletSurface;
      final end = (to.widget as Hero).child as WalletSurface;
      final turn = (start.child is _CardReverse) != (end.child is _CardReverse);
      return AnimatedBuilder(
        animation: animation,
        builder: (_, _) {
          final t = direction == HeroFlightDirection.push
              ? animation.value
              : 1 - animation.value;
          final tilt = Offset.lerp(start.tilt, end.tilt, t)!;
          final yaw = turn
              ? (t < .5 ? t : t - 1) * math.pi
              : math.sin(t * math.pi) * .08;
          return WalletSurface(
            finish: end.finish,
            tilt: Offset(
              tilt.dx * (turn ? (2 * t - 1).abs() : 1) + yaw,
              tilt.dy,
            ),
            lift: start.lift + (end.lift - start.lift) * t,
            child: t < .5 ? start.child : end.child,
          );
        },
      );
    },
    child: surface,
  );
}

class _CardFace extends StatelessWidget {
  final _InspectionActions? actions;
  const _CardFace({
    this.actions,
    this.dimBalance = false,
    required this.account,
    required this.balance,
    required this.hidden,
    this.shift = 0,
    this.covered = false,
  });
  final bool covered;
  final bool dimBalance;
  final Account account;
  final int balance;
  final bool hidden;
  final double shift;

  @override
  Widget build(BuildContext context) {
    final selection = context.watch<SettingsStore?>()?.walletArt(account.id);
    final art = WalletArt.of(account, selection);
    final photo = _photoPath(selection);
    final brightness = Theme.of(context).brightness;
    final ink = photo == null ? art.ink : Colors.white;
    final amount = hidden ? '••••••' : rupiahText(balance);
    final balanceInk = dimBalance ? ink.withValues(alpha: .26) : ink;
    return LayoutBuilder(
      builder: (context, box) => Material(
        color: art.palette(brightness).start,
        borderRadius: BorderRadius.circular(WalletSize.radius(box.maxWidth)),
        clipBehavior: Clip.antiAlias,
        child: _CardBackground(
          art: art,
          shift: shift,
          covered: covered,
          longAmount: amount.length > 11,
          photo: photo,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              actions != null
                  ? 9
                  : covered
                  ? 12
                  : 18,
              18,
              18,
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: (box.maxHeight / 128).clamp(.8, 1.35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (account.iconKey == null && art.hasMark)
                        WalletMark(art: art, size: 24)
                      else
                        WalletIconView(account: account, color: ink, size: 23),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          account.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ink,
                            fontSize: covered ? 17 : 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.5,
                          ),
                        ),
                      ),
                      if (covered)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: box.maxWidth * .45,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              amount,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: balanceInk,
                              ),
                            ),
                          ),
                        )
                      else if (actions != null)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: box.maxWidth * .47,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: actions!,
                          ),
                        )
                      else
                        Icon(Icons.arrow_outward_rounded, color: ink, size: 20),
                    ],
                  ),
                  if (!covered) ...[
                    const Spacer(),
                    Text(
                      'Saldo tersedia',
                      style: TextStyle(
                        color: balanceInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        amount,
                        maxLines: 1,
                        style: TextStyle(
                          color: balanceInk,
                          fontSize: amount.length > 14 ? 25 : 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.8,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keep the print and financial text separate from the moving reflection.
class _CardBackground extends StatelessWidget {
  const _CardBackground({
    required this.art,
    required this.shift,
    required this.covered,
    required this.longAmount,
    required this.photo,
    required this.child,
  });
  final WalletArt art;
  final double shift;
  final bool covered;
  final bool longAmount;
  final String? photo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (photo case final path?) return _PhotoFace(path: path, child: child);
    // The perspective transform, foil and coating stay live. Keep printed
    // artwork fixed on the card during inspection so it can be raster cached.
    return CustomPaint(
      isComplex: true,
      painter: WalletPrint(
        art,
        shift,
        brightness: Theme.of(context).brightness,
        covered: covered,
        longAmount: longAmount,
      ),
      child: RepaintBoundary(child: child),
    );
  }
}

class _ArtPicker extends StatefulWidget {
  const _ArtPicker({required this.account});
  final Account account;
  @override
  State<_ArtPicker> createState() => _ArtPickerState();
}

class _ArtPickerState extends State<_ArtPicker> {
  bool picking = false;
  Future<void> _pick() async {
    if (picking) return;
    setState(() => picking = true);
    try {
      final selection = await _choosePhoto();
      if (selection == null) return;
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
        await _removePhoto(selection);
        return;
      }
      Navigator.pop(context, selection);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gambar tidak dapat dibuka')),
        );
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  String query = '';
  @override
  Widget build(BuildContext context) {
    final saved = context.watch<SettingsStore>().walletArt(widget.account.id);
    final selected = WalletArt.fromSelection(saved)?.name ?? saved;
    final automatic = WalletArt.of(widget.account, null);
    final items = WalletArt.values
        .where(
          (v) =>
              v.label.toLowerCase().contains(query) ||
              v.aliases.contains(query),
        )
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .85,
        child: SafeArea(
          child: Column(
            children: [
              Text(
                'Desain kartu',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: TextField(
                  decoration: InputDecoration(
                    suffixIcon: IconButton(
                      tooltip: 'Pilih gambar kartu',
                      onPressed: picking ? null : _pick,
                      icon: Icon(
                        _photoPath(selected) == null
                            ? Icons.add_photo_alternate_outlined
                            : Icons.photo_rounded,
                      ),
                    ),
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Cari bank, e-wallet, atau kartu',
                  ),
                  onChanged: (v) =>
                      setState(() => query = v.trim().toLowerCase()),
                ),
              ),
              if (query.isEmpty)
                ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: Text('Otomatis · ${automatic.label}'),
                  trailing: selected == null
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(context, ''),
                ),
              if (items.isEmpty) const Text('Desain tidak ditemukan'),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    childAspectRatio: WalletSize.aspect,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemBuilder: (_, i) {
                    final art = items[i];
                    return Semantics(
                      button: true,
                      selected: selected == art.name,
                      child: Material(
                        borderRadius: BorderRadius.circular(7),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.pop(context, art.name),
                          child: CustomPaint(
                            painter: WalletPrint(
                              art,
                              0,
                              brightness: Theme.of(context).brightness,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(13),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (selected == art.name)
                                    Icon(
                                      Icons.check_circle,
                                      color: art.ink,
                                      size: 18,
                                    )
                                  else if (art.hasMark)
                                    WalletMark(art: art, size: 18),
                                  const Spacer(),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      art.label,
                                      style: TextStyle(
                                        color: art.ink,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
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

Future<void> openWalletActivity(BuildContext context, Account account) =>
    Navigator.of(context)
        .push(EsokMotion.route<void>((_) => _WalletActivity(account: account)));

class _WalletActivity extends StatelessWidget {
  const _WalletActivity({required this.account});
  final Account account;
  @override
  Widget build(BuildContext context) {
    final store = context.watch<MoneyStore>();
    final hidden = context.amountsHidden;
    final entries = store.monthTransactions
        .where((t) => t.accountId == account.id || t.toAccountId == account.id)
        .toList();
    return Scaffold(
      backgroundColor: EsokColors.of(context).canvas,
      appBar: AppBar(
        title: Text(account.name),
        actions: [
          if (context.watch<SettingsStore?>() case final settings?) ...[
            IconButton(
              icon: Icon(
                settings.favoriteWallet == account.id
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
              ),
              tooltip: settings.favoriteWallet == account.id
                  ? 'Lepas dari widget'
                  : 'Favoritkan di widget',
              onPressed: () async {
                await settings.setFavoriteWallet(
                  settings.favoriteWallet == account.id ? null : account.id,
                );
                await WidgetSync.push();
              },
            ),
            IconButton(
              icon: const Icon(Icons.palette_outlined),
              tooltip: 'Desain kartu',
              onPressed: () async {
                final settings = context.read<SettingsStore>();
                final picked = await showModalBottomSheet<String>(
                  context: context,
                  showDragHandle: true,
                  useSafeArea: true,
                  isScrollControlled: true,
                  sheetAnimationStyle: EsokMotion.presentation(context),
                  builder: (_) => _ArtPicker(account: account),
                );
                if (picked != null) {
                  final old = settings.walletArt(account.id);
                  await settings.setWalletArt(
                    account.id,
                    picked.isEmpty ? null : picked,
                  );
                  if (old != picked) {
                    await _removePhoto(old);
                    await WidgetSync.push();
                  }
                }
              },
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(18),
          itemCount: entries.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _WalletFrame(
                    child: AspectRatio(
                      aspectRatio: WalletSize.aspect,
                      child: _walletHero(
                        account,
                        EsokMotion.reduced(context),
                        WalletSurface(
                          finish: _finish(context, account),
                          tilt: const Offset(-.18, .12),
                          interactive: true,
                          child: _CardFace(
                            account: account,
                            balance: store.balanceForAccount(account.id),
                            hidden: hidden,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Catat transaksi'),
                    onPressed: () async {
                      final saved = await Navigator.of(context).push<String>(
                        EsokMotion.route<String>(
                          (_) => TxEditorPage(initialAccountId: account.id),
                        ),
                      );
                      if (saved != null) {
                        await store.setMonth(DateTime.parse(saved));
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Aktivitas · ${monthTitle(store.month)}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (entries.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: Text('Belum ada transaksi bulan ini.'),
                    ),
                ],
              );
            }
            final tx = entries[index - 1];
            final out =
                (tx.isExpense ||
                    (tx.isTransfer && tx.accountId == account.id)) !=
                (tx.amount < 0);
            return TransactionActions.swipe(
              context,
              store,
              tx,
              revealSavedMonth: false,
              child: ListTile(
                onTap: tx.kind == 'adjustment'
                    ? null
                    : () => TransactionActions.show(
                        context,
                        store,
                        tx,
                        revealSavedMonth: false,
                      ),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  hidden || tx.isTransfer
                      ? (tx.isTransfer
                            ? 'Transfer'
                            : store.categoryName(tx.categoryId))
                      : tx.note ?? store.categoryName(tx.categoryId),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(shortDateTitle(DateTime.parse(tx.date))),
                trailing: Text(
                  hidden
                      ? '••••••'
                      : '${out ? "−" : "+"}${rupiahText(tx.amount.abs())}',
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
