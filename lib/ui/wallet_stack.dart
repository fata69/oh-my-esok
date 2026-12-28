part of 'wallet_deck.dart';

class WalletStack extends StatefulWidget {
  const WalletStack({
    super.key,
    required this.accounts,
    required this.store,
    required this.hidden,
  });
  final List<Account> accounts;
  final MoneyStore store;
  final bool hidden;
  @override
  State<WalletStack> createState() => _WalletStackState();
}

class _WalletStackState extends State<WalletStack> {
  // Only the cards behind the selected one are still. Cache that layer for
  // the gesture, never a full page or a long, off-screen list.
  final _backdrop = SnapshotController();
  final _inspecting = ValueNotifier<String?>(null);
  bool _spread = false;
  final _pointers = <int, Offset>{};
  double? _span;
  String? _moving;
  List<Account>? _preview;
  bool _saving = false;
  final _top = ValueNotifier<double>(0);
  double _anchor = 0;
  double _step = 0;
  Offset _finger = Offset.zero;
  EdgeDraggingAutoScroller? _scroller;

  @override
  void didUpdateWidget(WalletStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Data, art and privacy changes must be visible during inspection.
    _backdrop.allowSnapshotting = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _backdrop.allowSnapshotting = false;
  }

  @override
  void dispose() {
    _backdrop.dispose();
    _inspecting.dispose();
    _top.dispose();
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  void _touch(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _pointers.remove(event.pointer);
      if (_pointers.length < 2) _span = null;
      return;
    }
    _pointers[event.pointer] = event.position;
    if (_pointers.length != 2 || _moving != null) return;
    final distance = (_pointers.values.first - _pointers.values.last).distance;
    _span ??= distance;
    final change = distance - _span!;
    if ((!_spread && change > 36) || (_spread && change < -36)) {
      _span = distance;
      setState(() {
        _spread = !_spread;
      });
    }
  }

  double _localY(Offset position) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(position).dy;

  void _start(
    Account account,
    int index,
    double step,
    LongPressStartDetails details,
  ) {
    if (_saving || _pointers.length > 1) return;
    final scroll = Scrollable.maybeOf(context);
    if (scroll != null) {
      _scroller = EdgeDraggingAutoScroller(
        scroll,
        velocityScalar: 10,
        onScrollViewScrolled: _updateDrag,
      );
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _moving = account.id;
      _preview = widget.accounts.toList();
      _step = step;
      _top.value = index * step;
      _finger = details.globalPosition;
      _anchor = _localY(_finger) - _top.value;
    });
  }

  void _updateDrag() {
    if (!mounted || _moving == null) return;
    final order = _preview!;
    final current = order.indexWhere((a) => a.id == _moving);
    final y = (_localY(_finger) - _anchor).clamp(
      0.0,
      (order.length - 1) * _step,
    );
    final target = (y / _step).round();
    // Only the dragged card moves between slots. Rebuild the deck once
    // the order changes, not on every pointer event and scroll tick.
    _top.value = y;
    if (current != target) {
      setState(() => order.insert(target, order.removeAt(current)));
      HapticFeedback.selectionClick();
    }
  }

  Future<void> _drop({bool cancel = false}) async {
    if (_moving == null) return;
    _scroller?.stopAutoScroll();
    _scroller = null;
    final ids = _preview!.map((a) => a.id).toList();
    final changed = widget.accounts.indexed.any(
      (e) => e.$1 >= ids.length || ids[e.$1] != e.$2.id,
    );
    final save =
        !cancel &&
        changed &&
        ids.length == widget.accounts.length &&
        widget.accounts.every((a) => ids.contains(a.id));
    setState(() {
      _moving = null;
      _saving = save;
      if (!save) _preview = null;
    });
    if (!save) return;
    try {
      await widget.store.reorderAccounts(ids);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Urutan dompet belum tersimpan.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _preview = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = _preview ?? widget.accounts;
    final reduced = EsokMotion.reduced(context);
    final duration = reduced ? Duration.zero : EsokMotion.enter;
    final last = accounts.length - 1;
    final header =
        50.0 +
        (MediaQuery.textScalerOf(context).scale(17).clamp(17.0, 23.0) - 17) *
            1.6;
    return SnapshotWidget(
      controller: _backdrop,
      autoresize: true,
      child: _WalletFrame(
        child: LayoutBuilder(
          builder: (context, box) {
            final height = box.maxWidth / WalletSize.aspect;
            final step = _spread ? height + 12 : header;
            final moving = accounts.indexWhere((a) => a.id == _moving);
            // Paint the grabbed card last while keeping its original gesture recognizer.
            final order = [
              for (int i = 0; i < accounts.length; i++)
                if (i != moving) i,
              if (moving >= 0) moving,
            ];
            Widget card(int i) {
              final a = accounts[i];
              final finish = _finish(context, a);
              final balance = widget.store.balanceForAccount(a.id);
              final held = i == moving;
              final covered = !held && !_spread && i < last;
              Future<void> tap(BuildContext slot) async {
                if (_moving != null || _inspecting.value != null) return;
                final box = slot.findRenderObject()! as RenderBox;
                final navigator = Navigator.of(context);
                final origin = box.localToGlobal(
                  Offset.zero,
                  ancestor: navigator.overlay!.context.findRenderObject(),
                );
                final route = PageRouteBuilder<void>(
                  opaque: false,
                  barrierColor: Colors.transparent,
                  transitionDuration: reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 880),
                  reverseTransitionDuration: reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 590),
                  pageBuilder: (_, animation, _) => _WalletInspection(
                    account: a,
                    store: widget.store,
                    hidden: widget.hidden,
                    source: origin & box.size,
                    exposed: covered ? header : box.size.height,
                    transition: animation,
                  ),
                );
                HapticFeedback.lightImpact();
                _inspecting.value = a.id;
                _backdrop.allowSnapshotting =
                    !reduced &&
                    !_spread &&
                    height + last * step <= MediaQuery.sizeOf(context).height;
                try {
                  await navigator.push(route);
                  await route.completed;
                } finally {
                  if (mounted) {
                    _backdrop.allowSnapshotting = false;
                    _inspecting.value = null;
                  }
                }
              }

              return ValueListenableBuilder<double>(
                key: ValueKey('stack-${a.id}'),
                valueListenable: held ? _top : AlwaysStoppedAnimation(i * step),
                builder: (_, y, child) => AnimatedPositioned(
                  duration: held ? Duration.zero : duration,
                  curve: EsokMotion.settle,
                  left: 0,
                  right: 0,
                  height: height,
                  top: y,
                  child: child!,
                ),
                child: Builder(
                  builder: (slot) => ValueListenableBuilder<String?>(
                    valueListenable: _inspecting,
                    builder: (_, id, _) => Opacity(
                      opacity: id == a.id ? 0 : 1,
                      child: Semantics(
                        button: true,
                        excludeSemantics: true,
                        onTap: () => tap(slot),
                        label:
                            '${a.name}, ${widget.hidden ? "saldo disembunyikan" : rupiahText(balance)}, ${i + 1} dari ${accounts.length}',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => tap(slot),
                          onLongPressStart: last == 0
                              ? null
                              : (details) => _start(a, i, step, details),
                          onLongPressMoveUpdate: (details) {
                            if (_moving != a.id) return;
                            _finger = details.globalPosition;
                            _updateDrag();
                            _scroller?.startAutoScrollIfNecessary(
                              Rect.fromCenter(
                                center: _finger,
                                width: 24,
                                height: 110,
                              ),
                            );
                          },
                          onLongPressEnd: (_) {
                            if (_moving == a.id) _drop();
                          },
                          onLongPressCancel: () {
                            if (_moving == a.id) _drop(cancel: true);
                          },
                          child: AnimatedScale(
                            scale: held ? 1.035 : 1,
                            duration: duration,
                            curve: EsokMotion.settle,
                            child: WalletSurface(
                              stacked: true,
                              finish: finish,
                              tilt: held
                                  ? const Offset(-.22, .18)
                                  : Offset.zero,
                              child: _CardFace(
                                account: a,
                                balance: balance,
                                hidden: widget.hidden,
                                dimBalance: id != null,
                                covered: covered,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            return Listener(
              onPointerDown: _touch,
              onPointerMove: _touch,
              onPointerUp: _touch,
              onPointerCancel: _touch,
              child: AnimatedContainer(
                duration: duration,
                curve: EsokMotion.settle,
                height: height + last * step,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [for (final index in order) card(index)],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
