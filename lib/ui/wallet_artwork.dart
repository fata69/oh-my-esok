part of 'wallet_print.dart';

// Hand-drawn, local interpretations of issuer artwork. Paths are normalized
// once, on first use. Tilt only changes the canvas transform.
class _PathBuilder implements PathProxy {
  final path = Path()..fillType = PathFillType.evenOdd;

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void close() => path.close();
}

class _Layer {
  _Layer(this.color, this.data, [this.stroke = 0]);
  final int color;
  final String data;
  final double stroke;
  late final Path path = _parse();

  Path _parse() {
    final builder = _PathBuilder();
    writeSvgPathDataToPath(data, builder);
    return builder.path;
  }

  late final Paint paint = Paint()
    ..color = Color(color)
    ..style = stroke == 0 ? PaintingStyle.fill : PaintingStyle.stroke
    ..strokeWidth = stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
}

void _paintLayers(
  Canvas canvas,
  Size size,
  List<_Layer> layers,
  double width,
  double height, {
  Shader? foil,
}) {
  canvas.save();
  canvas.scale(size.width / width, size.height / height);
  for (final layer in layers) {
    if (foil == null) {
      canvas.drawPath(layer.path, layer.paint);
    } else {
      final paint = Paint()
        ..style = layer.paint.style
        ..strokeWidth = layer.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..shader = foil;
      canvas.drawPath(layer.path, paint);
    }
  }
  canvas.restore();
}

class WalletMark extends StatelessWidget {
  const WalletMark({super.key, required this.art, required this.size});
  final WalletArt art;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tilt = art.finish == CardFinish.metal
        ? WalletTilt.of(context)
        : Offset.zero;
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _MarkPainter(art, tilt),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.art, this.tilt);
  final Offset tilt;
  final WalletArt art;
  @override
  void paint(Canvas canvas, Size size) {
    final x = math.sin(tilt.dx * 4 + tilt.dy * 2);
    final foil = tilt == Offset.zero
        ? null
        : LinearGradient(
            begin: Alignment(x - 1, -.6),
            end: Alignment(x + 1, .6),
            colors: const [
              Color(0xffffd060),
              Color(0xffabffe6),
              Colors.white,
              Color(0xffdfbbff),
              Color(0xffffc259),
            ],
          ).createShader(const Rect.fromLTWH(0, 0, 24, 24));
    _paintLayers(canvas, size, _marks[art]!, 24, 24, foil: foil);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.art != art || oldDelegate.tilt != tilt;
}

// Compact symbols stay visible on a covered card. The account name is
// always rendered as text, including aliases and personalized labels.
const _white = 0xffffffff;
const _circle = 'M1 12a11 11 0 1 0 22 0a11 11 0 1 0 -22 0Z';
const _s =
    'M15.5 8.5C14 6.1 8.5 6.5 8.5 9.4C8.5 12.7 16 10.6 16 14.5C16 17.9 10 18.3 8 15.8';
final _mandiri = [
  _Layer(
    0xffffc526,
    'M1 12C5 5 7 13 11 8C15 3 18 12 24 5L22 11C17 17 14 9 10 14C6 19 5 11 0 18Z',
  ),
];
final _bri = [
  _Layer(
    _white,
    'M4 2H20Q22 2 22 4V20Q22 22 20 22H4Q2 22 2 20V4Q2 2 4 2Z M7 22V7L17 16V22M17 16L12 11L17 7V2',
    2,
  ),
];
final _bni = [
  _Layer(
    0xffff7921,
    'M1 15L11 3V21H8V16H1ZM5 14H8V10ZM13 12L21 3H24L18 10C26 9 25 22 18 21C12 21 10 16 13 12ZM15 15A3 3 0 1 0 21 15A3 3 0 1 0 15 15Z',
  ),
];
final _marks = <WalletArt, List<_Layer>>{
  WalletArt.gopay: [
    _Layer(
      _white,
      'M2 9Q2 5 6 5L14 2Q18 1 19 5H15L6 7H18Q22 7 22 11V17Q22 21 18 21H6Q2 21 2 17ZM7 9Q5 9 5 11V12H7V11H17V9ZM15 15A2 2 0 1 0 19 15A2 2 0 1 0 15 15Z',
    ),
  ],
  WalletArt.dana: [
    _Layer(_white, '$_circle M5 8C11 5 13 11 19 8V16C13 19 11 13 5 16Z'),
  ],
  WalletArt.ovo: [
    _Layer(_white, '$_circle M4 12a8 8 0 1 0 16 0a8 8 0 1 0 -16 0Z'),
    _Layer(_white, 'M7 12a5 5 0 1 0 10 0a5 5 0 1 0 -10 0Z', 2),
  ],
  WalletArt.shopee: [
    _Layer(
      _white,
      'M2 7Q2 5 5 4L16 1Q19 0 19 4L5 6H20Q22 6 22 9V19Q22 22 19 22H5Q2 22 2 19Z',
    ),
    _Layer(
      0xffee4926,
      'M15.4 10C13.5 8 9 8.2 9 11C9 14 15.6 12.4 15.6 15.8C15.6 18.8 10.5 19 8.6 17',
      1.8,
    ),
  ],
  WalletArt.linkaja: [
    _Layer(
      _white,
      'M6 2L3 17H14L15 13H8L10 2ZM18 2H23L19 12H16ZM15 15a2 2 0 1 0 4 0a2 2 0 1 0 -4 0Z M1 21Q10 17 23 19Q11 20 1 24Z',
    ),
  ],
  WalletArt.seabank: [
    _Layer(_white, _circle),
    _Layer(0xfff16100, _s, 2),
    _Layer(
      0xff216bda,
      'M1 15Q8 15 12 18Q16 21 23 16V19Q18 24 12 21Q7 18 1 18Z',
    ),
  ],
  WalletArt.bca: [
    _Layer(0xff003976, _circle, 1.6),
    _Layer(
      0xff003976,
      'M12 17C12 12 6 5 12 4C18 5 12 12 12 17ZM11 17C10 14 3 14 4 9C7 6 10 11 11 17ZM13 17C14 14 21 14 20 9C17 6 14 11 13 17ZM7 18H17V20H7Z',
    ),
  ],
  WalletArt.mandiri: _mandiri,
  WalletArt.emoney: _mandiri,
  WalletArt.bri: _bri,
  WalletArt.brizzi: _bri,
  WalletArt.bni: _bni,
  WalletArt.tapcash: _bni,
  WalletArt.jago: [
    _Layer(0xffffc62c, 'M11 3A9 9 0 1 0 21 13', 4.8),
    _Layer(0xfffe8539, 'M16 3.7A9 9 0 0 1 20.5 8', 4.8),
  ],
  WalletArt.blu: [
    _Layer(0xff00efdd, 'M4 3V14A8 8 0 1 0 9 7', 3.6),
    _Layer(_white, 'M8 14Q11 11 13 13T17 12Q16 19 10 17Z'),
  ],
  WalletArt.flazz: [
    _Layer(0xff0752a1, 'M14 6Q22 12 14 18M18 3Q28 12 18 21', 2.2),
    _Layer(0xffffb000, 'M8 1H15L9 10H14L2 24L6 14H1Z'),
  ],
  WalletArt.jakcard: [
    _Layer(_white, 'M12 1L16 7H8ZM7 9H17L14 12L15 19H19L22 22H2L5 19H9L10 12Z'),
  ],
  WalletArt.jenius: [
    _Layer(0xfffb361f, 'M1 12a7 7 0 1 0 14 0a7 7 0 1 0 -14 0Z', 2.3),
    _Layer(0xffff8023, 'M9 12a7 7 0 1 0 14 0a7 7 0 1 0 -14 0Z', 2.3),
  ],
  WalletArt.doku: [
    _Layer(
      _white,
      'M1 1H6A5 5 0 0 1 6 11H1ZM4 4V8H6A2 2 0 0 0 6 4ZM13 6A5 5 0 1 0 23 6A5 5 0 1 0 13 6ZM16 6A2 2 0 1 0 20 6A2 2 0 1 0 16 6ZM1 13H4V17L8 13H12L7 18L12 23H8L4 19V23H1ZM13 13H16V18A2 2 0 1 0 20 18V13H23V18A5 5 0 1 1 13 18Z',
    ),
  ],
  WalletArt.isaku: [
    _Layer(_white, 'M5 12L15 8L12 18L19 15L17 20L7 23L10 13L4 16Z'),
    _Layer(0xffff8c20, 'M11 4a3.3 3.3 0 1 0 6.6 0a3.3 3.3 0 1 0 -6.6 0Z'),
  ],
  WalletArt.sakuku: [
    _Layer(_white, 'M2 9V15Q2 22 12 22T22 15V9M5 10L15 3L20 10', 2.7),
    _Layer(_white, 'M8 12H16V15H8Z'),
  ],
  WalletArt.superbank: [
    _Layer(0xffafee00, 'M20 9A9 9 0 1 0 20 16M10 12H21L15 6M21 12L15 18', 3.3),
  ],
  WalletArt.saqu: [
    _Layer(0xffff4b58, 'M6 11A4 4 0 0 1 10 4H12M17 4H20', 5.3),
    _Layer(0xffff9627, 'M18 13A4 4 0 0 1 14 20H12M7 20H4', 5.3),
  ],
};

// 340 × 214 with bleed for horizontal parallax. Keep the lower left clear
// for balances and the top strip quiet for stacked cards and inspect actions.
final _illustrations = <WalletArt, List<_Layer>>{
  WalletArt.gopay: [
    _Layer(
      0x5525ffe6,
      'M176 215V132Q176 107 196 95L345 33Q363 22 380 31V260H176Z',
    ),
    _Layer(
      0xff00e6e7,
      'M179 161V132Q179 109 199 99L345 39Q363 30 380 44V57L201 118Q183 126 179 161Z',
    ),
    _Layer(0xff0078ad, 'M180 174V144Q180 125 200 117L371 55V240H180Z'),
    _Layer(
      0xff36f8e3,
      'M182 165V151Q182 133 206 126L374 80V95L206 136Q186 140 182 165Z',
    ),
    _Layer(0xaa00c9eb, 'M182 264V163Q182 142 206 136L379 93V265Z'),
    _Layer(0x990066a5, 'M380 123L304 143C266 153 272 211 312 201L380 184Z'),
    _Layer(0xff48ffe1, 'M293 171a12 13 0 1 0 24 -5a12 13 0 1 0 -24 5Z'),
  ],
  WalletArt.dana: [
    _Layer(
      0x4392f7ff,
      'M126 216C205 197 154 81 270 92C324 98 350 84 381 30V241H126Z',
    ),
    _Layer(
      0x6627dfff,
      'M109 224C201 205 185 111 246 113S332 143 387 52V244H109Z',
    ),
    _Layer(0x553adaff, 'M124 228C191 219 216 120 288 143S365 129 387 103V233Z'),
    _Layer(
      0x30ffffff,
      'M201 116a86 86 0 1 0 172 0a86 86 0 1 0 -172 0Z M234 88C273 57 298 114 341 81V144C302 179 273 118 234 153Z',
    ),
    _Layer(0x99e5ffff, 'M234 88C273 57 298 114 341 81', 2),
  ],
  WalletArt.ovo: [
    _Layer(
      0x634a00ef,
      'M191 130a106 106 0 1 0 212 0a106 106 0 1 0 -212 0Z',
      13,
    ),
    _Layer(0xff9c5cff, 'M210 130a87 87 0 1 0 174 0a87 87 0 1 0 -174 0Z', 18),
    _Layer(0xffcf9aff, 'M244 130a53 53 0 1 0 106 0a53 53 0 1 0 -106 0Z', 18),
    _Layer(0x500e0069, 'M172 232L373 31V241Z'),
    _Layer(0x8cddc6ff, 'M210 130A87 87 0 0 1 297 43', 2),
  ],
  WalletArt.shopee: [
    _Layer(0x6dffbb46, 'M168 258L218 87Q222 74 232 71L353 27L399 234Z'),
    _Layer(0xb2ff8121, 'M175 248L232 95L380 50L399 244Z'),
    _Layer(0xfffd4420, 'M184 245L237 100L383 75V245Z'),
    _Layer(
      0x77ffd1a8,
      'M336 118C300 92 255 114 275 141C287 158 325 159 315 184S260 212 235 187',
      16,
    ),
  ],
  WalletArt.linkaja: [
    _Layer(0x29ff9196, 'M145 244L217 36L275 23L208 238Z'),
    _Layer(0x58ff737b, 'M237 127L263 76L378 58L355 111Z'),
    _Layer(
      0xd3ffffff,
      'M246 123L213 183H269L296 157H256L276 117ZM301 145L315 74L350 66L321 140ZM292 166a12 12 0 1 0 24 0a12 12 0 1 0 -24 0Z',
    ),
    _Layer(0xfffe9d7b, 'M135 230Q238 171 387 187Q228 202 158 244Z'),
  ],
  WalletArt.seabank: [
    _Layer(0x77ffbb26, 'M194 165a103 103 0 1 0 206 0a103 103 0 1 0 -206 0Z'),
    _Layer(0x66ffdd8c, 'M209 165a88 88 0 1 0 176 0a88 88 0 1 0 -176 0Z', 2),
    _Layer(0xff226bdb, 'M153 243C234 63 276 206 382 107V232Z'),
    _Layer(0xff6ad9ff, 'M145 242C235 94 294 236 385 116V252Z'),
    _Layer(0xff1148b2, 'M134 254C235 118 305 257 385 134V252Z'),
  ],

  WalletArt.bca: [
    for (final tile in [
      'M-23 56h99q13 0 13 13v54q0 13 -13 13h-99Z',
      'M48 29h70q9 0 9 9v63q0 9 -9 9h-70q-9 0 -9 -9v-63q0 -9 9 -9Z',
      'M98 65h57q10 0 10 10v57q0 10 -10 10h-57q-10 0 -10 -10v-57q0 -10 10 -10Z',
      'M53 91h92q14 0 14 14v94q0 14 -14 14h-92q-14 0 -14 -14v-94q0 -14 14 -14Z',
      'M137 14h30q5 0 5 5v30q0 5 -5 5h-30q-5 0 -5 -5v-30q0 -5 5 -5Z',
      'M174 89h33q7 0 7 7v33q0 7 -7 7h-33q-7 0 -7 -7v-33q0 -7 7 -7Z',
      'M194 116h58q10 0 10 10v58q0 10 -10 10h-58q-10 0 -10 -10v-58q0 -10 10 -10Z',
      'M229 55h27q6 0 6 6v27q0 6 -6 6h-27q-6 0 -6 -6v-27q0 -6 6 -6Z',
      'M261 112h17q4 0 4 4v17q0 4 -4 4h-17q-4 0 -4 -4v-17q0 -4 4 -4Z',
    ]) ...[_Layer(0x351a8ee9, tile), _Layer(0x99f1ffff, tile, 1.5)],
  ],
  WalletArt.mandiri: [
    _Layer(0x6636130a, 'M140 224Q181 124 264 -5Q350 125 391 222Z'),
    for (final side in [
      'M260 26C236 77 184 110 185 163Q186 190 224 217M260 26C284 77 336 110 335 163Q334 190 296 217',
      'M260 40C241 84 195 113 195 162Q195 188 231 217M260 40C279 84 325 113 325 162Q325 188 289 217',
      'M260 61L260 221M256 106C198 121 249 169 214 169C193 169 209 135 219 151Q226 162 214 159M264 106C322 121 271 169 306 169C327 169 311 135 301 151Q294 162 306 159',
      'M260 201C248 177 219 195 214 174C232 184 245 157 260 201ZM260 201C272 177 301 195 306 174C288 184 275 157 260 201Z',
    ])
      _Layer(0xffe69b3c, side, 1.8),
    _Layer(
      0xffffcb66,
      'M260 56C244 80 242 97 260 106C278 97 276 80 260 56ZM260 119Q228 130 260 169Q292 130 260 119ZM219 121Q224 93 248 88Q242 109 219 121ZM301 121Q296 93 272 88Q278 109 301 121Z',
    ),
    _Layer(
      0xffc78536,
      'M171 212Q188 169 214 218Q193 203 171 212ZM349 212Q332 169 306 218Q327 203 349 212Z',
    ),
  ],
  WalletArt.jago: [
    _Layer(
      0xff581584,
      'M122 240C211 189 120 53 290 39C368 33 387 61 390 207V248Z',
    ),
    _Layer(0xffffc629, 'M269 80A69 69 0 1 0 350 153', 37),
    _Layer(0xffff813e, 'M310 85Q330 93 341 113', 37),
    _Layer(0xffa545c2, 'M242 149a38 38 0 1 0 76 0a38 38 0 1 0 -76 0Z'),
  ],
  WalletArt.blu: [
    _Layer(
      0xff00d9eb,
      'M-40 240C38 241 122 223 165 195C265 177 260 78 380 106V245H-40Z',
    ),
    _Layer(
      0xff0081a4,
      'M-40 245C96 242 162 200 216 182C277 188 302 121 380 134V250H-40Z',
    ),
    _Layer(
      0xff00f1cc,
      'M-40 251C107 239 161 207 206 194C310 146 294 221 380 153V250H-40Z',
    ),
    _Layer(0xff00bbbf, 'M130 240C217 145 307 223 380 169V250Z'),
  ],
  WalletArt.bri: [
    _Layer(0xff008be6, 'M117 236L333 22L390 21V250Z'),
    _Layer(0xff00439f, 'M174 223L294 103L353 162V240Z'),
    _Layer(0xff40ddff, 'M160 229L318 71L382 132', 2),
    _Layer(0xffff9520, 'M202 250L367 85V112L229 250Z'),
    _Layer(0x775aceff, 'M253 250L370 133V154L280 250Z'),
  ],
  WalletArt.bni: [
    for (int i = 0; i < 6; i++)
      _Layer(
        i == 0 ? 0xffff8a34 : 0x8803eee2,
        'M138 ${206 + i * 7}q67 -10 76 -76q5 -34 35 -25c-2 -61 74 -74 83 -26q25 -22 56 -11',
        i == 0 ? 4 : 1.6,
      ),
    _Layer(0xffff7c1d, 'M225 224Q233 161 284 173Q302 100 387 129V238Z'),
    _Layer(0xff00546b, 'M228 236Q239 168 288 183Q319 117 388 140V247Z'),
    _Layer(0xff65ebd3, 'M244 246Q250 179 295 193Q330 128 380 155', 2),
  ],

  WalletArt.flazz: [
    _Layer(0xff0059bc, 'M-40 2H380M-40 212H380', 5),
    _Layer(
      0xff0061bc,
      'M252 84Q301 117 252 158M273 65Q342 117 273 176M294 46Q382 117 294 193',
      11,
    ),
    _Layer(0xffffb300, 'M217 48H263L222 105H255L176 199L205 126H174Z'),
  ],
  WalletArt.brizzi: [
    _Layer(0xff004bbb, 'M106 251L315 18Q331 1 340 15L382 58V240Z'),
    _Layer(0xff008dec, 'M151 246L314 61Q331 40 348 61L385 102V234Z'),
    _Layer(0xffff8f14, 'M148 273L331 75L378 116V142L332 103Z'),
    _Layer(0xff00316e, 'M228 250L332 129L389 182V250Z'),
    _Layer(0x9096e9ff, 'M236 257L332 143L382 193', 2),
  ],
  WalletArt.tapcash: [
    for (int i = 0; i < 5; i++)
      _Layer(
        [0xffff3474, 0xffff9720, 0xfffbf241, 0xff1cf6bd, 0xff387aff][i],
        'M116 ${196 + i * 8}C190 ${250 + i * 8} 248 ${38 + i * 8} 376 ${93 + i * 8}',
        3,
      ),
    _Layer(0xffff9429, 'M229 136V78L306 52V117M229 94L305 69', 7),
    _Layer(
      0xff39ffdf,
      'M198 141a16 12 -24 1 0 31 -11a16 12 -24 1 0 -31 11Z M275 121a16 12 -24 1 0 31 -11a16 12 -24 1 0 -31 11Z',
    ),
  ],
  WalletArt.emoney: [
    _Layer(
      0xff4c2ddb,
      'M-48 86C112 -36 247 298 391 24V83C188 318 96 9 -48 86Z',
    ),
    _Layer(
      0xffff5984,
      'M134 258C276 202 157 59 393 25C180 92 333 245 134 258Z',
    ),
    _Layer(
      0xffff8758,
      'M160 248C315 181 148 46 401 65C187 76 346 235 160 248Z',
    ),
    _Layer(
      0xffbd86ff,
      'M57 252C176 146 303 279 391 56C325 314 230 164 57 252Z',
    ),
    _Layer(0xff5dc5ff, 'M148 252C224 162 333 246 380 96', 3),
  ],
  WalletArt.jakcard: [
    _Layer(0xffffab49, 'M181 151a86 86 0 1 0 172 0a86 86 0 1 0 -172 0Z'),
    _Layer(
      0xffe45330,
      'M102 227V168H170V112H179V90H185V112H195V178H205V137H233V201H289V161H305V120H325V147H348V113H383V242Z',
    ),
    _Layer(0xfffff1b4, 'M264 50C248 61 262 67 252 72Q271 85 264 50Z'),
    _Layer(
      0xff76213c,
      'M247 78H275L267 87L271 163H296L282 178V191H243V178L227 163H251L255 87Z',
    ),
    _Layer(
      0xff401637,
      'M109 232V202H188V160H203V188H223V199H235V187H291V182H320V164H333V188H384V241Z',
    ),
  ],
  WalletArt.jenius: [
    _Layer(0x26ffffff, 'M104 224L301 -16H380V234Z'),
    _Layer(0xfffa2c1c, 'M207 109a35 35 0 1 0 70 0a35 35 0 1 0 -70 0Z', 10),
    _Layer(0xeeff781e, 'M245 109a35 35 0 1 0 70 0a35 35 0 1 0 -70 0Z', 10),
    _Layer(0xfffd3b18, 'M-44 211H380', 7),
    _Layer(0xffff8728, 'M180 211H380', 7),
  ],
  WalletArt.doku: [
    _Layer(
      0x68ff6d6b,
      'M191 49H245A42 42 0 0 1 245 133H191ZM219 76H245A15 15 0 0 1 245 106H219Z',
    ),
    _Layer(
      0x4effcac7,
      'M296 91a42 42 0 1 0 84 0a42 42 0 1 0 -84 0ZM324 91a14 14 0 1 0 28 0a14 14 0 1 0 -28 0Z',
    ),
    _Layer(
      0x66ff737a,
      'M191 144H219V176L249 144H288L247 186L288 228H249L219 196V228H191ZM296 144H324V187Q324 214 358 195V231Q296 239 296 187Z',
    ),
  ],
  WalletArt.isaku: [
    _Layer(0xffff9031, 'M252 59a23 23 0 1 0 46 0a23 23 0 1 0 -46 0Z'),
    _Layer(
      0xff34d3df,
      'M180 147L313 88L282 181L382 142L371 203L201 245L247 157L180 186Z',
    ),
    _Layer(0xff1076cd, 'M247 157L313 88L282 181L201 245Z'),
  ],
  WalletArt.sakuku: [
    _Layer(0xff2186a8, 'M170 138L283 38L366 134L211 218Z'),
    _Layer(0xff49e1c9, 'M194 161L302 52L384 146L244 206Z'),
    _Layer(0xff1da59f, 'M261 126a24 24 0 1 0 48 0a24 24 0 1 0 -48 0Z'),
    _Layer(0xff026e8b, 'M174 129Q277 161 378 93V250H174Z'),
    _Layer(0xff3ee1dd, 'M174 129Q277 161 378 93', 3),
    _Layer(0xff2aabc7, 'M256 164H289', 10),
  ],
  WalletArt.superbank: [
    _Layer(0xffafee00, 'M334 81A76 76 0 1 0 332 168', 25),
    _Layer(0xffafee00, 'M250 125H346L300 79M346 125L300 171', 23),
  ],
  WalletArt.saqu: [
    _Layer(0xffff5264, 'M222 110A42 42 0 0 1 262 54H274M324 54H367', 38),
    _Layer(0xffff9734, 'M333 133A42 42 0 0 1 293 189H281M231 189H196', 38),
  ],
};
