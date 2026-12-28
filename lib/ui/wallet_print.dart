import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:path_parsing/path_parsing.dart';

import '../data/account.dart';
import 'wallet_surface.dart';

part 'wallet_artwork.dart';

enum _Motif { grid, wave, ribbon, orbit }

enum WalletArt {
  flazz('Flazz', r'flazz', 0xfff5faff, 0xffe8f4ff, 0xff005cba),
  brizzi('BRIZZI', r'brizzi', 0xff00297a, 0xff0091ed, 0xffff8812),
  tapcash('TapCash', r'tap ?cash', 0xff0b0f20, 0xff212341, 0xff35ffd2),
  emoney('Mandiri e-money', r'e[ -]?money', 0xff122279, 0xff184dfa, 0xffffd12a),
  jakcard('JakCard', r'jak ?card', 0xff8c1935, 0xffff792c, 0xffffd055),
  dana('DANA', r'dana', 0xff0059bc, 0xff1aa4fc, 0xff9efaff),
  gopay('GoPay', r'go[ -]?pay|gojek', 0xff034057, 0xff0194bb, 0xff49f4db),
  ovo('OVO', r'ovo', 0xff300884, 0xff7032ff, 0xffc9a8ff),
  shopee(
    'ShopeePay',
    r'shopee(?: ?pay)?|spay',
    0xffb5250d,
    0xffff572c,
    0xffffb489,
  ),
  linkaja('LinkAja', r'link ?aja', 0xffaf001e, 0xfffc2e35, 0xffffa797),
  isaku('i.saku', r'i[. ]?saku', 0xff0d3a93, 0xff00abc5, 0xfff88a28),
  sakuku('Sakuku', r'sakuku', 0xff113364, 0xff017e91, 0xff39e3cd),
  doku('DOKU', r'doku', 0xffa0021e, 0xfff52227, 0xffff7183),
  blu(
    'blu by BCA Digital',
    r'blu(?:debit)?|bca digital',
    0xff121419,
    0xff29262b,
    0xff00eddd,
  ),
  bca('BCA', r'(?:my)?bca|klikbca', 0xff80caff, 0xffd6f6ff, 0xff147fc9),
  mandiri('Mandiri', r'mandiri|livin', 0xff180f0b, 0xff613720, 0xfffcc254),
  bri('BRI', r'bri(?:mo)?', 0xff002967, 0xff006bd4, 0xffff9225),
  bni('BNI', r'bni|wondr', 0xff003d54, 0xff009f9c, 0xffff7526),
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
  jago('Jago', r'jago', 0xff441277, 0xff9033b6, 0xffffc427),
  jenius('Jenius', r'jenius', 0xffdedee4, 0xffffffff, 0xfff94628),
  seabank('SeaBank', r'sea ?bank', 0xffba3900, 0xffff820d, 0xff2673dd),
  neo(
    'neobank',
    r'neo(?: ?bank)?|bnc',
    0xff35284b,
    0xff634580,
    0xffffd645,
    _Motif.orbit,
  ),
  superbank('Superbank', r'super ?bank', 0xff101415, 0xff24282b, 0xffafee00),
  saqu('Bank Saqu', r'saqu', 0xff052290, 0xff104fe6, 0xffff684a),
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
    this._accent, [
    this._motif = _Motif.wave,
  ]);
  bool get hasMark => _marks.containsKey(this);
  final String label, aliases;
  final _Motif _motif;
  final int _start, _end, _accent;
  Color get start => Color(_start);
  Color get end => Color(_end);
  Color get accent => Color(_accent);
  CardFinish get finish => switch (this) {
    mandiri || jenius => CardFinish.metal,
    jago || superbank => CardFinish.matte,
    blu || ovo || saqu => CardFinish.satin,
    _ => CardFinish.glossy,
  };
  Color get ink => switch (this) {
    bca || flazz => const Color(0xff002d67),
    jenius => const Color(0xff202339),
    _ => Colors.white,
  };

  // Keep the text end deep and the lit edge saturated without tinting the ink.
  ({Color start, Color end, Color accent}) palette(Brightness brightness) {
    if (brightness == Brightness.dark) {
      switch (this) {
        case gopay:
          return const (
            start: Color(0xff003e68),
            end: Color(0xff00cdf4),
            accent: Color(0xff42ffe1),
          );
        case digital:
          return const (
            start: Color(0xff930939),
            end: Color(0xfffc345c),
            accent: Color(0xffffb9d2),
          );
        case bank:
          return const (
            start: Color(0xff28176b),
            end: Color(0xff7653ff),
            accent: Color(0xffbcafff),
          );
        case cash:
          return const (
            start: Color(0xff004734),
            end: Color(0xff00b985),
            accent: Color(0xff93ffcb),
          );
        default:
          break;
      }
    }
    return (start: start, end: end, accent: accent);
  }

  static final _patterns = {
    for (final art in values)
      if (art.aliases.isNotEmpty)
        art: RegExp(r'\b(?:' + art.aliases + r')\b', caseSensitive: false),
  };
  static WalletArt? recognize(String name) =>
      _patterns.entries.where((e) => e.value.hasMatch(name)).firstOrNull?.key;
  // Keep older manual selections on the same brand, even for renamed wallets.
  static WalletArt? fromSelection(String? selected) => switch (selected) {
    'bcaGold' || 'bcaPlatinum' => bca,
    'mandiriPriority' => mandiri,
    'jagoDigital' => jago,
    null => null,
    _ => values.where((v) => v.name == selected).firstOrNull,
  };

  static WalletArt of(Account account, String? selected) =>
      fromSelection(selected) ??
      recognize(account.name) ??
      switch (account.type) {
        'bank' => bank,
        'cash' => cash,
        _ => digital,
      };
}

/// Vector artwork moves with the swipe. Never paints a payment credential.
class WalletPrint extends CustomPainter {
  const WalletPrint(
    this.art,
    this.shift, {
    required this.brightness,
    this.covered = false,
    this.longAmount = false,
  });
  final bool longAmount;
  final Brightness brightness;
  final bool covered;
  final WalletArt art;
  final double shift;
  @override
  void paint(Canvas canvas, Size size) {
    final colors = art.palette(brightness);
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [colors.start, colors.end],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ).createShader(rect),
    );
    canvas.save();
    canvas.translate(shift * w * .09, 0);
    final brush = Paint()..isAntiAlias = true;
    final artwork = _illustrations[art];
    if (artwork != null) {
      if (art == WalletArt.flazz ||
          art == WalletArt.isaku ||
          art == WalletArt.gopay ||
          art == WalletArt.saqu) {
        canvas.translate(w * .04, 0);
      }
      _paintLayers(canvas, size, artwork, 340, 214);
    } else if (art._motif == _Motif.orbit) {
      for (int i = 0; i < 16; i++) {
        canvas.drawCircle(
          Offset(w * .89 + i * 1.2, h * .65 - i * 2.6),
          25 + i * 5.4,
          brush
            ..style = PaintingStyle.stroke
            ..strokeWidth = i % 5 == 0 ? 5 : 1.3
            ..color = colors.accent.withValues(alpha: .82 - i * .033),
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
            ..color = colors.accent.withValues(
              alpha: i == 2 ? .95 : .20 + i * .06,
            ),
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
            ..color = colors.accent.withValues(alpha: .65 - i * .021),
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
            ..color = colors.accent.withValues(alpha: .64 - i * .017),
        );
      }
    }
    canvas.restore();
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            colors.start.withValues(alpha: .55),
            colors.start.withValues(alpha: 0),
          ],
          stops: const [.25, .83],
        ).createShader(rect),
    );
    // Keep long balances legible across the bright edge during tilt.
    if (artwork != null &&
        longAmount &&
        !covered &&
        h >= 130 &&
        art.ink == Colors.white) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00000000), Color(0x68000000)],
            stops: [.46, .87],
          ).createShader(rect),
      );
    }
    if (covered) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colors.start.withValues(alpha: .69),
              colors.start.withValues(alpha: .78),
              colors.start.withValues(alpha: 0),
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
              colors.start.withValues(alpha: 0),
              colors.start.withValues(alpha: .85),
            ],
            stops: const [.48, 1],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(WalletPrint old) =>
      old.brightness != brightness ||
      old.shift != shift ||
      old.art != art ||
      old.longAmount != longAmount ||
      old.covered != covered;
}
