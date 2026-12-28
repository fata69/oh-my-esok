import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/account.dart';
import '../state/money_store.dart';
import '../state/settings_store.dart';
import '../util/format.dart';
import 'amount_privacy.dart';
import 'motion.dart';
import 'money_icon_catalog.dart';
import 'theme.dart';
import 'tx_editor_page.dart';
import 'wallet_surface.dart';

part 'wallet_stack.dart';
part 'wallet_inspection.dart';

enum _Motif { sun, grid, wave, chip, ribbon, orbit }

enum WalletArt {
  flazz('Flazz', r'flazz', 0xff122f71, 0xff0299c2, 0xffffa948, _Motif.chip),
  brizzi('BRIZZI', r'brizzi', 0xff093275, 0xff1065bf, 0xffffa62e, _Motif.chip),
  tapcash(
    'TapCash',
    r'tap ?cash',
    0xff005252,
    0xff0da68e,
    0xffff8c34,
    _Motif.chip,
  ),
  emoney(
    'Mandiri e-money',
    r'e[ -]?money',
    0xff0c204a,
    0xff1562a6,
    0xffffc62e,
    _Motif.chip,
  ),
  jakcard(
    'JakCard',
    r'jak ?card',
    0xff861735,
    0xffec593d,
    0xffffe8ae,
    _Motif.chip,
  ),
  dana('DANA', r'dana', 0xff0062c5, 0xff00aafe, 0xffb8fbff, _Motif.wave),
  gopay(
    'GoPay',
    r'go ?pay|gojek',
    0xff034057,
    0xff0194bb,
    0xff49f4db,
    _Motif.orbit,
  ),
  ovo('OVO', r'ovo', 0xff39107e, 0xff793ecb, 0xffd5aaff, _Motif.orbit),
  shopee(
    'ShopeePay',
    r'shopee(?: ?pay)?|spay',
    0xffa52616,
    0xfffa6324,
    0xffffc274,
    _Motif.ribbon,
  ),
  linkaja(
    'LinkAja',
    r'link ?aja',
    0xff9a0b24,
    0xfff13046,
    0xffffbdae,
    _Motif.grid,
  ),
  isaku(
    'i.saku',
    r'i[. ]?saku',
    0xff052b6b,
    0xff1265a2,
    0xfff78b3e,
    _Motif.wave,
  ),
  sakuku('Sakuku', r'sakuku', 0xff084483, 0xff1c8ed3, 0xffb2ebff, _Motif.grid),
  doku('DOKU', r'doku', 0xff401326, 0xffbd3145, 0xffff9888, _Motif.ribbon),
  blu(
    'blu by BCA Digital',
    r'blu|bca digital',
    0xff004f76,
    0xff01afca,
    0xff77fdeb,
    _Motif.wave,
  ),
  bca(
    'BCA',
    r'(?:my)?bca|klikbca',
    0xff07255e,
    0xff075ab5,
    0xff48e2ff,
    _Motif.grid,
  ),
  mandiri(
    'Mandiri',
    r'mandiri|livin',
    0xff0b2858,
    0xff005caf,
    0xffffca37,
    _Motif.ribbon,
  ),
  bri('BRI', r'bri(?:mo)?', 0xff003374, 0xff027ed0, 0xffffaf4d, _Motif.grid),
  bni('BNI', r'bni|wondr', 0xff004c55, 0xff008d8e, 0xffff8136, _Motif.orbit),
  bsi('BSI', r'bsi|byond', 0xff03504f, 0xff00a79c, 0xffffd178, _Motif.grid),
  btn('BTN', r'btn|bale', 0xff012f64, 0xff045b9b, 0xffffd64e, _Motif.ribbon),
  cimb(
    'CIMB Niaga',
    r'cimb|octo',
    0xff6e0a1c,
    0xffdc1631,
    0xffffa98e,
    _Motif.grid,
  ),
  permata(
    'Permata',
    r'permata(?:bank)?',
    0xff043250,
    0xff00698a,
    0xff9fe266,
    _Motif.orbit,
  ),
  ocbc('OCBC', r'ocbc', 0xff850b1b, 0xffe62b34, 0xffffe0dc, _Motif.wave),
  danamon(
    'Danamon',
    r'danamon',
    0xff9d290e,
    0xffec7523,
    0xffffd33c,
    _Motif.ribbon,
  ),
  mega(
    'Bank Mega',
    r'bank mega|mega',
    0xff4a294e,
    0xff9050aa,
    0xffff9322,
    _Motif.grid,
  ),
  dbs(
    'DBS',
    r'dbs|digibank',
    0xff1f1c2b,
    0xff51304a,
    0xffff4858,
    _Motif.ribbon,
  ),
  uob('UOB', r'uob|tmrw', 0xff022055, 0xff0058a3, 0xffff6765, _Motif.grid),
  bjb('bank bjb', r'bjb', 0xff0a3767, 0xff126aa9, 0xffffcb37, _Motif.wave),
  dki(
    'Bank DKI',
    r'dki|jakone',
    0xff782037,
    0xffe73c39,
    0xfffda765,
    _Motif.ribbon,
  ),
  jatim(
    'Bank Jatim',
    r'jatim',
    0xff850e36,
    0xffe02b43,
    0xffffc1b5,
    _Motif.orbit,
  ),
  jateng(
    'Bank Jateng',
    r'jateng',
    0xff20316a,
    0xff1369c4,
    0xffffa12a,
    _Motif.ribbon,
  ),
  jago('Jago', r'jago', 0xffffc232, 0xffffe772, 0xff662788, _Motif.sun),
  jenius('Jenius', r'jenius', 0xff004d78, 0xff019fce, 0xff96efff, _Motif.orbit),
  seabank(
    'SeaBank',
    r'sea ?bank',
    0xffac3811,
    0xfffb7e22,
    0xfffff19c,
    _Motif.wave,
  ),
  neo(
    'neobank',
    r'neo(?: ?bank)?|bnc',
    0xff35284b,
    0xff634580,
    0xffffd645,
    _Motif.orbit,
  ),
  superbank(
    'Superbank',
    r'super ?bank',
    0xff19292b,
    0xff406352,
    0xffddfc53,
    _Motif.grid,
  ),
  saqu('Bank Saqu', r'saqu', 0xff26294b, 0xff4746bf, 0xffb4ff8a, _Motif.wave),
  allo(
    'Allo Bank',
    r'allo(?: ?bank)?',
    0xff3c1435,
    0xffa72251,
    0xffffd148,
    _Motif.orbit,
  ),
  raya('Bank Raya', r'raya', 0xff163087, 0xff365ddf, 0xffff8e53, _Motif.ribbon),
  line(
    'LINE Bank',
    r'line ?bank',
    0xff004238,
    0xff009063,
    0xff9cff8a,
    _Motif.orbit,
  ),
  krom('Krom', r'krom', 0xff3b1767, 0xff802fd2, 0xfff0c4ff, _Motif.grid),
  cash('Tunai', r'tunai|cash', 0xff074333, 0xff187567, 0xffb4f5bb, _Motif.wave),
  bank('Bank', r'', 0xff25253c, 0xff504797, 0xffc4b6ff, _Motif.grid),
  digital(
    'Dompet digital',
    r'',
    0xff753048,
    0xffc24c52,
    0xffffd2a6,
    _Motif.wave,
  );

  const WalletArt(
    this.label,
    this.aliases,
    this._start,
    this._end,
    this._accent,
    this._motif,
  );
  final String label, aliases;
  final _Motif _motif;
  final int _start, _end, _accent;
  Color get start => Color(_start);
  Color get end => Color(_end);
  Color get accent => Color(_accent);
  Color get ink => this == jago ? const Color(0xff321345) : Colors.white;
  static final _patterns = {
    for (final art in values)
      if (art.aliases.isNotEmpty)
        art: RegExp(r'\b(?:' + art.aliases + r')\b', caseSensitive: false),
  };
  static WalletArt? recognize(String name) =>
      _patterns.entries.where((e) => e.value.hasMatch(name)).firstOrNull?.key;
  static WalletArt of(Account account, String? selected) =>
      values.where((v) => v.name == selected).firstOrNull ??
      recognize(account.name) ??
      switch (account.type) {
        'bank' => bank,
        'cash' => cash,
        _ => digital,
      };
}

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
                                  return WalletSurface(
                                    tilt: Offset(
                                      t * (1 - t.abs()) * 1.45,
                                      (1 - enter) * .38,
                                    ),
                                    child: HeroMode(
                                      enabled: !reduced,
                                      child: Hero(
                                        tag: 'wallet-${account.id}',
                                        child: _CardFace(
                                          account: account,
                                          balance: balance,
                                          hidden: widget.hidden,
                                          shift: t + .6 * (1 - enter),
                                        ),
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
    final art = WalletArt.of(
      account,
      context.watch<SettingsStore?>()?.walletArt(account.id),
    );
    final ink = art.ink;
    final balanceInk = dimBalance ? ink.withValues(alpha: .26) : ink;
    return LayoutBuilder(
      builder: (context, box) => Material(
        color: art.start,
        borderRadius: BorderRadius.circular(WalletSize.radius(box.maxWidth)),
        clipBehavior: Clip.antiAlias,
        child: _CardBackground(
          art: art,
          shift: shift,
          covered: covered,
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
                              hidden ? '••••••' : rupiahText(balance),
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
                        hidden ? '••••••' : rupiahText(balance),
                        maxLines: 1,
                        style: TextStyle(
                          color: balanceInk,
                          fontSize: 28,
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

/// Only the artwork depends on tilt. Reuse the text, icons and their layout.
class _CardBackground extends StatelessWidget {
  const _CardBackground({
    required this.art,
    required this.shift,
    required this.covered,
    required this.child,
  });
  final WalletArt art;
  final double shift;
  final bool covered;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tilt = WalletTilt.of(context);
    return CustomPaint(
      painter: _CardArt(
        art,
        shift - tilt.dx * .72 + tilt.dy * .4,
        covered: covered,
      ),
      child: RepaintBoundary(child: child),
    );
  }
}

/// Vector artwork moves with the swipe. Never paints a payment credential.
class _CardArt extends CustomPainter {
  const _CardArt(this.art, this.shift, {this.covered = false});
  final bool covered;
  final WalletArt art;
  final double shift;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [art.start, art.end],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ).createShader(rect),
    );
    canvas.save();
    canvas.translate(shift * w * .09, 0);
    final brush = Paint()..isAntiAlias = true;
    if (art._motif == _Motif.orbit) {
      for (int i = 0; i < 16; i++) {
        canvas.drawCircle(
          Offset(w * .89 + i * 1.2, h * .65 - i * 2.6),
          25 + i * 5.4,
          brush
            ..style = PaintingStyle.stroke
            ..strokeWidth = i % 5 == 0 ? 5 : 1.3
            ..color = art.accent.withValues(alpha: .82 - i * .033),
        );
      }
    } else if (art._motif == _Motif.ribbon) {
      canvas.translate(w * .82, h * .60);
      canvas.rotate(.52 + shift * .12);
      for (int i = 0; i < 6; i++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH((i - 2) * 29, -h + i * 17, 23, h * 1.75),
            const Radius.circular(15),
          ),
          brush
            ..color = art.accent.withValues(
              alpha: i == 2 ? .95 : .20 + i * .06,
            ),
        );
      }
    } else if (art._motif == _Motif.chip) {
      canvas.translate(w * .86, h * .47);
      canvas.scale((h / 170).clamp(.50, 1.0));
      for (int i = 0; i < 17; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: 16 + i * 6),
          -.95,
          2.2,
          false,
          brush
            ..color = art.accent.withValues(alpha: .95 - i * .047)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-43, -22, 45, 36),
          const Radius.circular(8),
        ),
        brush
          ..style = PaintingStyle.fill
          ..color = art.accent,
      );
      for (int i = 0; i < 3; i++) {
        canvas.drawLine(
          Offset(-33 + i * 12, -22),
          Offset(-33 + i * 12, 14),
          brush
            ..strokeWidth = 1
            ..color = art.start.withValues(alpha: .4),
        );
      }
    } else if (art == WalletArt.jago) {
      for (int i = 0; i < 5; i++) {
        final r = h * (.48 - i * .082);
        canvas.drawCircle(
          Offset(w * .91, h * .76),
          r,
          brush
            ..color = [
              art.accent,
              const Color(0xfffe8541),
              const Color(0xffffd757),
              const Color(0xff9140a0),
              art.accent,
            ][i],
        );
      }
    } else if (art._motif == _Motif.grid) {
      canvas.translate(w * .85, h * .62);
      canvas.rotate(-.58 + shift * .15);
      for (int i = 0; i < 26; i++) {
        final r = 36 + i * 4.3;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(i * 1.4, 0),
              width: r * 1.22,
              height: r * 1.85,
            ),
            Radius.circular(r * .28),
          ),
          brush
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.35
            ..color = art.accent.withValues(alpha: .65 - i * .021),
        );
        canvas.rotate(.026);
      }
    } else {
      for (int i = 0; i < 32; i++) {
        final y = h * (.33 + i * .025);
        final path = Path()
          ..moveTo(w * .26, h * 1.25)
          ..cubicTo(
            w * .60,
            h * (.98 + i * .012),
            w * .65,
            y - h * .92,
            w * 1.18,
            y,
          );
        canvas.drawPath(
          path,
          brush
            ..style = PaintingStyle.stroke
            ..strokeWidth = i == 0 ? 3 : 1.4
            ..color = art.accent.withValues(alpha: .64 - i * .017),
        );
      }
    }
    canvas.restore();
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            art.start.withValues(alpha: .55),
            art.start.withValues(alpha: 0),
          ],
          stops: const [.25, .83],
        ).createShader(rect),
    );
    if (covered) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              art.start.withValues(alpha: .69),
              art.start.withValues(alpha: .78),
              art.start.withValues(alpha: 0),
            ],
            stops: [0, 40 / h, 80 / h],
          ).createShader(rect),
      );
    }
    if (h < 130) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              art.start.withValues(alpha: 0),
              art.start.withValues(alpha: .85),
            ],
            stops: const [.48, 1],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_CardArt old) =>
      old.shift != shift || old.art != art || old.covered != covered;
}

class _ArtPicker extends StatefulWidget {
  const _ArtPicker({required this.account});
  final Account account;
  @override
  State<_ArtPicker> createState() => _ArtPickerState();
}

class _ArtPickerState extends State<_ArtPicker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final selected = context.watch<SettingsStore>().walletArt(
      widget.account.id,
    );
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
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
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
                            painter: _CardArt(art, 0),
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
                                    ),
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
          if (context.watch<SettingsStore?>() != null)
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
                  await settings.setWalletArt(
                    account.id,
                    picked.isEmpty ? null : picked,
                  );
                }
              },
            ),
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
                      child: WalletSurface(
                        tilt: const Offset(-.18, .12),
                        interactive: true,
                        child: HeroMode(
                          enabled: !EsokMotion.reduced(context),
                          child: Hero(
                            tag: 'wallet-${account.id}',
                            child: _CardFace(
                              account: account,
                              balance: store.balanceForAccount(account.id),
                              hidden: hidden,
                            ),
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
            return ListTile(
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
            );
          },
        ),
      ),
    );
  }
}
