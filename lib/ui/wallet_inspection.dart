part of 'wallet_deck.dart';

/// The card rises from its slot and settles just above the same spot.
class _WalletInspection extends StatefulWidget {
  const _WalletInspection({
    required this.account,
    required this.store,
    required this.hidden,
    required this.source,
    required this.exposed,
    required this.transition,
  });
  final Account account;
  final MoneyStore store;
  final bool hidden;
  final Rect source;
  final double exposed;
  final Animation<double> transition;

  @override
  State<_WalletInspection> createState() => _WalletInspectionState();
}

class _WalletInspectionState extends State<_WalletInspection>
    with SingleTickerProviderStateMixin {
  late final _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 470),
    value: 1,
  );
  final _sensor = ValueNotifier(Offset.zero);
  StreamSubscription<dynamic>? _subscription;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active =
        Platform.isAndroid &&
        !EsokMotion.reduced(context) &&
        ModalRoute.isCurrentOf(context) == true;
    if (active && _subscription == null) {
      _subscription = const EventChannel('esok/wallet-motion')
          .receiveBroadcastStream()
          .listen((event) {
            if (mounted &&
                event is List &&
                event.length == 2 &&
                _dragAngle.value == null) {
              _sensor.value = Offset(event[0] as double, event[1] as double);
            }
          }, onError: (Object _) {});
    } else if (!active && _subscription != null) {
      _subscription!.cancel();
      _subscription = null;
      _sensor.value = Offset.zero;
    }
  }

  final _dragAngle = ValueNotifier<Offset?>(null);
  Offset _from = Offset.zero,
      _to = Offset.zero,
      _start = Offset.zero,
      _motion = Offset.zero;
  Offset get _angle =>
      _dragAngle.value ??
      Offset.lerp(_from, _to, EsokMotion.settle.transform(_settle.value))!;
  int get _side => (_angle.dx / math.pi).round();

  @override
  void dispose() {
    _subscription?.cancel();
    _sensor.dispose();
    _dragAngle.dispose();
    _settle.dispose();
    super.dispose();
  }

  void _rest(int side) {
    // A tilt that settles back on the same face should stay silent.
    if (side.isOdd != (_to.dx / math.pi).round().isOdd) {
      HapticFeedback.selectionClick();
    }
    _from = _angle;
    _dragAngle.value = null;
    _to = Offset(side * math.pi, 0);
    if (EsokMotion.reduced(context)) {
      setState(() => _settle.value = 1);
    } else {
      _settle.forward(from: 0);
    }
  }

  void _close() {
    if (ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop();
  }

  void _drag(DragUpdateDetails event, double width) {
    _motion += event.delta;
    if (EsokMotion.reduced(context)) return;
    _dragAngle.value =
        _start +
        Offset(_motion.dx * math.pi / (width * .84), -_motion.dy * 2 / width);
  }

  void _end(DragEndDetails event) {
    if (_motion.dy > _motion.dx.abs() * 1.2 &&
        (_motion.dy > 70 || event.velocity.pixelsPerSecond.dy > 650)) {
      _close();
      return;
    }
    final velocity = event.velocity.pixelsPerSecond.dx;
    if (velocity.abs() > 800 &&
        _motion.dx.abs() > 36 &&
        (_start.dx / math.pi).round() == _side) {
      _rest(_side + velocity.sign.toInt());
    } else {
      _rest(_side);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final reduced = EsokMotion.reduced(context);
    final area = media.size;
    final safe = Rect.fromLTRB(
      media.padding.left,
      media.padding.top,
      area.width - media.padding.right,
      area.height - media.padding.bottom,
    );
    final source = widget.source;
    final width = math
        .min(
          source.width,
          math.min(safe.width - 40, (safe.height - 40) * WalletSize.aspect),
        )
        .clamp(160.0, 400.0);
    final height = width / WalletSize.aspect;
    // Keep the controls reachable even for a partially scrolled slot.
    final target = Rect.fromLTWH(
      (source.center.dx - width / 2).clamp(
        safe.left,
        math.max(safe.left, safe.right - width),
      ),
      (source.top - 14).clamp(
        safe.top + 16,
        math.max(safe.top + 16, safe.bottom - height - 20),
      ),
      width,
      height,
    );
    final covered = widget.exposed < source.height;
    // Pull just far enough to clear the lip, then reveal the rest in place.
    final liftDistance = source.height * (covered ? .30 : .18);
    final travel = math.min(
      liftDistance,
      math.max(0.0, source.top - safe.top - 8),
    );
    final high = source.shift(Offset(0, -travel));
    final hidden =
        context.watch<SettingsStore?>()?.hideAmounts ?? widget.hidden;
    final store = context.watch<MoneyStore?>() ?? widget.store;
    final account = widget.account;
    final finish = _finish(context, account);
    void activity() => Navigator.of(context)
        .push(EsokMotion.route<void>((_) => _WalletActivity(account: account)));
    // Reuse the same face widgets across animation ticks. Provider changes
    // still rebuild this scope, including edits made on the activity page.
    final balance = store.balanceForAccount(account.id);
    final actions = _InspectionActions(
      opacity: widget.transition.drive(
        CurveTween(curve: const Interval(.77, 1, curve: Curves.easeOut)),
      ),
      onActivity: activity,
      onAdd: () => _quickEntry(context, account, store),
      onFlip: () => _rest(_side + 1),
      onClose: _close,
    );
    _CardFace face({bool inSlot = false, bool ready = false}) => _CardFace(
      actions: ready ? actions : null,
      account: account,
      balance: balance,
      hidden: hidden,
      covered: inSlot,
    );
    final slot = face(inSlot: true);
    final pulling = face();
    final front = face(ready: true);
    final reverse = _CardReverse(
      actions: actions,
      account: account,
      store: store,
      hidden: hidden,
    );
    return Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          widget.transition,
          _settle,
          _dragAngle,
          _sensor,
        ]),
        builder: (context, _) {
          final progress = widget.transition.value;
          final pull = const Interval(
            0,
            .48,
            curve: Curves.easeInOutCubic,
          ).transform(progress);
          final present = const Interval(
            .48,
            1,
            curve: Curves.easeInOutCubic,
          ).transform(progress);
          final dim = const Interval(
            .15,
            .9,
            curve: Curves.easeInOut,
          ).transform(progress);
          final bounds = Rect.lerp(
            Rect.lerp(source, high, pull),
            target,
            present,
          )!;
          final arc = math.sin(present * math.pi);
          final hand = _angle + _sensor.value;
          // Change faces only at the edge-on point, including the resting
          // tilt. Keep the reverse upright when the horizontal axis flips.
          final rotation = hand.dx % (2 * math.pi);
          final turn = rotation > math.pi ? rotation - 2 * math.pi : rotation;
          final yaw = turn * present - .32 * arc - .20 * present;
          final pitch = hand.dy * present + .18 * arc + .13 * present;
          final side = (yaw / math.pi).round();
          final back = side.isOdd;
          final tilt = reduced
              ? Offset.zero
              : Offset(yaw - side * math.pi, back ? -pitch : pitch);
          final reveal = const Interval(
            0,
            .52,
            curve: Curves.easeInOut,
          ).transform(present);
          final slotBottom = source.top + widget.exposed;
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _close,
                  child: ColoredBox(
                    key: const ValueKey('inspect-scrim'),
                    color: Colors.black.withValues(alpha: .10 * dim),
                  ),
                ),
              ),
              Positioned.fill(
                child: ClipRect(
                  clipper: _SlotClipper(
                    covered && reveal < 1
                        ? slotBottom +
                              (bounds.bottom + 32 - slotBottom) * reveal
                        : area.height,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fromRect(
                        rect: bounds,
                        child: GestureDetector(
                          key: const ValueKey('inspect-card'),
                          behavior: HitTestBehavior.opaque,
                          onTap: activity,
                          onPanStart: (_) {
                            _settle.stop();
                            _start = _angle;
                            _motion = Offset.zero;
                          },
                          onPanUpdate: (event) => _drag(event, width),
                          onPanEnd: _end,
                          onPanCancel: () => _rest(_side),
                          child: _walletHero(
                            account,
                            reduced,
                            WalletSurface(
                              tilt: tilt,
                              finish: finish,
                              lift: present,
                              child: back
                                  ? reverse
                                  : covered && pull < .25
                                  ? slot
                                  : actions.opacity.value > 0
                                  ? front
                                  : pulling,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SlotClipper extends CustomClipper<Rect> {
  const _SlotClipper(this.bottom);
  final double bottom;
  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, 0, size.width, bottom);
  @override
  bool shouldReclip(_SlotClipper old) => bottom != old.bottom;
}

class _InspectionActions extends StatelessWidget {
  const _InspectionActions({
    required this.opacity,
    required this.onActivity,
    required this.onAdd,
    required this.onFlip,
    required this.onClose,
  });

  final Animation<double> opacity;
  final VoidCallback onActivity, onFlip, onClose, onAdd;

  Widget _button(String label, IconData icon, VoidCallback onPressed) =>
      IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: DecoratedBox(
          decoration: const BoxDecoration(
            color: Colors.black45,
            shape: BoxShape.circle,
          ),
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
        ),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 42, height: 44),
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      );

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: opacity,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button('Catat transaksi', Icons.add_rounded, onAdd),
        _button('Aktivitas', Icons.history_rounded, onActivity),
        _button('Balik kartu', Icons.flip_rounded, onFlip),
        _button('Tutup', Icons.close_rounded, onClose),
      ],
    ),
  );
}

class _CardReverse extends StatelessWidget {
  final _InspectionActions actions;
  const _CardReverse({
    required this.actions,
    required this.account,
    required this.store,
    required this.hidden,
  });
  final Account account;
  final MoneyStore store;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final art = WalletArt.of(
      account,
      context.watch<SettingsStore?>()?.walletArt(account.id),
    );
    int income = 0, expense = 0;
    final days = List<int>.filled(
      DateTime(store.month.year, store.month.month + 1, 0).day,
      0,
    );
    for (final tx in store.monthTransactions) {
      if (tx.accountId != account.id) continue;
      if (tx.isIncome) income += tx.amount;
      if (tx.isExpense) {
        expense += tx.amount;
        final day = DateTime.tryParse(tx.date)?.day;
        if (day != null && day <= days.length) days[day - 1] += tx.amount;
      }
    }
    return LayoutBuilder(
      builder: (context, box) => Material(
        color: art.palette(Theme.of(context).brightness).start,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(WalletSize.radius(box.maxWidth)),
        child: CustomPaint(
          painter: WalletPrint(
            art,
            0,
            brightness: Theme.of(context).brightness,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: art
                  .palette(Theme.of(context).brightness)
                  .start
                  .withValues(alpha: .78),
            ),
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: 340,
                height: 340 / WalletSize.aspect,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 18),
                      ColoredBox(
                        color: const Color(0xff15161b),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: actions,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(21, 18, 21, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                monthTitle(store.month),
                                style: TextStyle(
                                  fontSize: 15,
                                  color: art.ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (!hidden && expense > 0)
                              Semantics(
                                label: 'Pengeluaran harian',
                                child: CustomPaint(
                                  key: const ValueKey('wallet-days'),
                                  size: const Size(116, 26),
                                  painter: _DailyBars(days, art.ink),
                                ),
                              ),
                          ],
                        ),
                      ),
                      for (final (label, amount) in [
                        ('Masuk', income),
                        ('Keluar', expense),
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 21,
                            vertical: 5,
                          ),
                          child: Row(
                            children: [
                              Text(label, style: TextStyle(color: art.ink)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    hidden ? '••••••' : rupiahText(amount),
                                    style: TextStyle(
                                      color: art.ink,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DailyBars extends CustomPainter {
  const _DailyBars(this.days, this.ink);
  final List<int> days;
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final peak = days.reduce(math.max);
    if (peak <= 0) return;
    final step = size.width / days.length;
    final brush = Paint()
      ..strokeWidth = step * .62
      ..strokeCap = StrokeCap.round;
    for (final (i, amount) in days.indexed) {
      final x = (i + .5) * step;
      final y = size.height - 1;
      canvas.drawLine(
        Offset(x, y),
        Offset(x, y - math.max(.3, (size.height - 2) * amount / peak)),
        brush..color = amount == 0 ? ink.withValues(alpha: .25) : ink,
      );
    }
  }

  @override
  bool shouldRepaint(_DailyBars oldDelegate) =>
      days != oldDelegate.days || oldDelegate.ink != ink;
}
