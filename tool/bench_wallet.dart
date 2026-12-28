// Run as a separate target on a disposable Android device:
// flutter build apk --profile -t tool/bench_wallet.dart
// Install, launch and capture the WALLET_BENCH lines from adb logcat.
// This entry point never opens the user's database.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show FrameTiming, FramePhase;

import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/gestures.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jadwal/data/account.dart';
import 'package:jadwal/data/account_dao.dart';
import 'package:jadwal/data/category.dart';
import 'package:jadwal/data/category_dao.dart';
import 'package:jadwal/data/money_transaction.dart';
import 'package:jadwal/data/money_transaction_dao.dart';
import 'package:jadwal/data/task.dart';
import 'package:jadwal/state/money_store.dart';
import 'package:jadwal/ui/wallet_deck.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _names = ['DANA', 'BCA', 'Jago', 'Tunai'];

class _Accounts implements AccountDao {
  @override
  Future<List<Account>> all() async => [
    for (final (i, name) in _names.indexed)
      Account(
        id: name,
        name: name,
        type: 'bank',
        openingBalance: 3500000,
        sortOrder: i,
        archived: false,
        createdAt: i,
      ),
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Categories implements CategoryDao {
  @override
  Future<List<MoneyCategory>> all() async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Transactions implements MoneyTransactionDao {
  @override
  Future<List<MoneyTransaction>> all() async {
    final now = today();
    return List.generate(
      5000,
      (i) => MoneyTransaction(
        id: '$i',
        amount: 10000,
        kind: i % 8 < 4 ? 'income' : 'expense',
        accountId: _names[i % 4],
        createdAt: i,
        date: dateKey(DateTime(now.year, now.month - i ~/ 250, 1)),
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Store extends MoneyStore {
  _Store() : super(_Categories(), _Accounts(), _Transactions());
  int balances = 0, months = 0;
  @override
  int balanceForAccount(String id) {
    balances++;
    return super.balanceForAccount(id);
  }

  @override
  List<MoneyTransaction> get monthTransactions {
    months++;
    return super.monthTransactions;
  }
}

Future<void> _wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

class _Routes extends NavigatorObserver {
  int depth = 0;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => depth++;
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => depth--;
}

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  final store = _Store();
  await store.init();
  final key = GlobalKey();
  final nav = GlobalKey<NavigatorState>();
  final routes = _Routes();
  runApp(
    ChangeNotifierProvider<MoneyStore>.value(
      value: store,
      child: MaterialApp(
        navigatorKey: nav,
        navigatorObservers: [routes],
        home: Scaffold(
          body: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Center(
                child: SizedBox(
                  width: 370,
                  child: WalletStack(
                    key: key,
                    store: store,
                    accounts: store.activeAccounts,
                    hidden: false,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await binding.endOfFrame;
  await _wait(1400);
  final box = key.currentContext!.findRenderObject()! as RenderBox;
  final slot = box.localToGlobal(Offset(box.size.width / 2, 50));
  final dispatcher = binding.platformDispatcher;
  final timings = <FrameTiming>[];
  binding.addTimingsCallback(timings.addAll);
  int pointer = 0;
  final clock = Stopwatch()..start();
  void down(Offset p) => binding.handlePointerEvent(
    PointerDownEvent(position: p, pointer: ++pointer, timeStamp: clock.elapsed),
  );
  void up(Offset p) => binding.handlePointerEvent(
    PointerUpEvent(position: p, pointer: pointer, timeStamp: clock.elapsed),
  );
  final samples = <Map<String, Object>>[];
  // One warm-up, then three open / drag / flip / activity / back / close cycles.
  for (int i = 0; i <= 3; i++) {
    final marks = <int>[];
    void mark() => marks.add(dispatcher.frameData.frameNumber);
    store.balances = store.months = 0;
    mark();
    final tap = slot + const Offset(0, 24);
    down(tap);
    up(tap);
    await _wait(1100);
    if (!nav.currentState!.canPop()) throw StateError('Card did not open');
    mark();
    final center = slot + const Offset(0, 86);
    down(center);
    var last = center;
    for (int j = 1; j <= 36; j++) {
      await binding.endOfFrame;
      final point = center + Offset(78 * math.sin(j * math.pi / 36), -j * .75);
      binding.handlePointerEvent(
        PointerMoveEvent(
          buttons: kPrimaryButton,
          position: point,
          pointer: pointer,
          delta: point - last,
          timeStamp: clock.elapsed,
        ),
      );
      last = point;
    }
    up(last);
    await _wait(620);
    mark();
    final flip = slot + const Offset(82, 17);
    down(flip);
    up(flip);
    await _wait(680);
    if (store.months == 0) throw StateError('Card did not flip');
    mark();
    down(center);
    up(center);
    await _wait(720);
    if (routes.depth != 3) throw StateError('Activity did not open');
    mark();
    nav.currentState!.pop();
    await _wait(720);
    if (routes.depth != 2) {
      throw StateError('Activity did not return to inspection');
    }
    mark();
    down(const Offset(24, 92));
    up(const Offset(24, 92));
    await _wait(800);
    if (nav.currentState!.canPop()) throw StateError('Card did not close');
    mark();
    if (i > 0) {
      samples.add({
        'marks': marks,
        'balances': store.balances,
        'months': store.months,
      });
    }
  }
  await _wait(1600);
  void emit(Object data) =>
      debugPrintSynchronously('WALLET_BENCH ${jsonEncode(data)}');
  emit({
    'hz': dispatcher.views.first.display.refreshRate,
    'stages': ['open', 'drag', 'flip', 'activity', 'return', 'close'],
    'samples': samples,
  });
  for (int i = 0; i < timings.length; i += 16) {
    emit([
      for (final t in timings.skip(i).take(16))
        [
          t.frameNumber,
          t.buildDuration.inMicroseconds,
          t.rasterDuration.inMicroseconds,
          t.timestampInMicroseconds(FramePhase.vsyncStart),
          t.timestampInMicroseconds(FramePhase.rasterFinish),
        ],
    ]);
  }
  emit('done');
}
