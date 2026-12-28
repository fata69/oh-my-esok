import 'dart:convert';

import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jadwal/data/account.dart';
import 'package:jadwal/data/money_transaction.dart';
import 'package:jadwal/state/money_inbox.dart';
import 'package:jadwal/state/money_store.dart';
import 'package:jadwal/state/settings_store.dart';
import 'package:jadwal/ui/wallet_deck.dart';
import 'package:jadwal/ui/wallet_surface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Ledger extends Fake with ChangeNotifier implements MoneyStore {
  final rows = <MoneyTransaction>[];
  int balanceReads = 0, monthReads = 0;
  int _balance = 12500;

  void updateBalance(int amount) {
    _balance = amount;
    notifyListeners();
  }

  @override
  List<MoneyTransaction> get monthTransactions {
    monthReads++;
    return rows;
  }

  @override
  DateTime get month => DateTime(2026, 12);
  List<String> savedOrder = [];
  @override
  Future<void> reorderAccounts(List<String> orderedIds) async {
    savedOrder = orderedIds;
  }

  @override
  int balanceForAccount(String id) {
    balanceReads++;
    return _balance;
  }

  @override
  List<Account> get activeAccounts => const [
    Account(
      id: 'a',
      name: 'Gaji',
      type: 'bank',
      sortOrder: 0,
      archived: false,
      createdAt: 0,
    ),
  ];
  @override
  Future<List<MoneyTransaction>> allTransactions() async => rows;
  @override
  Future<void> addTransaction(MoneyTransaction transaction) async =>
      rows.add(transaction);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('id_ID'));
  late MoneyInbox inbox;
  late _Ledger store;
  late List<Map<String, dynamic>> entries;
  late bool granted;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Map<String, dynamic> entry(
    String id, {
    int amount = 12500,
    String source = 'BRImo',
    String kind = 'expense',
    String wallet = 'a',
    bool review = false,
  }) => {
    'id': 'notice-$id',
    'at': DateTime(2026, 12, 28, 13, 35).millisecondsSinceEpoch,
    'amount': amount,
    'kind': kind,
    'wallet': wallet,
    'source': source,
    'review': review,
  };

  setUp(() {
    store = _Ledger();
    inbox = MoneyInbox();
    granted = true;
    entries = [];
    messenger.setMockMethodCallHandler(MoneyInbox.channel, (call) async {
      switch (call.method) {
        case 'read':
          return {
            'granted': granted,
            'sources': {'BRImo': 'a', 'Gmail': ''},
            'entries': jsonEncode(entries),
          };
        case 'finish':
          entries.removeWhere((e) => e['id'] == call.arguments);
        case 'review':
          entries.singleWhere((e) => e['id'] == call.arguments)['review'] =
              true;
        case 'clear':
          entries.clear();
        default:
          throw UnimplementedError(call.method);
      }
      return null;
    });
  });
  tearDown(() {
    inbox.detach();
    messenger.setMockMethodCallHandler(MoneyInbox.channel, null);
    inbox.dispose();
  });
  test('serializes listener events, keeps date and never replays an acknowledged ID', () async {
    entries.addAll([entry('1'), entry('2', amount: 85000, kind: 'income')]);
    inbox.attach(store);
    await Future.wait([inbox.refresh(), inbox.refresh()]);
    expect(inbox.failed, isFalse);
    expect(store.rows.map((t) => t.kind), ['expense', 'income']);
    expect(store.rows.first.time, '13:35');
    expect(store.rows.first.date, '2026-12-28');
    expect(store.rows.first.categoryId, isNull);
    entries.add(entry('1'));
    await inbox.refresh();
    expect(store.rows, hasLength(2));
    expect(entries, isEmpty);
  });
  test(
    'manual match, stale wallet, untrusted mail and transfers remain drafts',
    () async {
      store.rows.add(
        MoneyNotice.fromJson(entry('manual')..['id'] = 'manual').draft,
      );
      entries.addAll([
        entry('repeat'),
        entry('stale', wallet: 'old', amount: 2),
        entry('mail', source: 'Gmail', amount: 3),
        entry('transfer', amount: 4, review: true),
      ]);
      inbox.attach(store);
      await inbox.refresh();
      expect(inbox.pending, hasLength(4));
      expect(store.rows, hasLength(1));
      store.rows.clear();
      await inbox.refresh();
      expect(store.rows, isEmpty);
      await inbox.finish('notice-mail');
      expect(inbox.pending, hasLength(3));
      await inbox.clear();
      expect(inbox.pending, isEmpty);
      expect(entries, isEmpty);
    },
  );
  test('revoked access holds pending events', () async {
    granted = false;
    entries.add(entry('pending'));
    inbox.attach(store);
    await inbox.refresh();
    expect(store.rows, isEmpty);
    expect(inbox.pending, hasLength(1));
  });
  test('card recognition prioritizes payment products over the bank name', () {
    expect(WalletArt.recognize('BCA Flazz'), WalletArt.flazz);
    expect(WalletArt.recognize('Mandiri e-money'), WalletArt.emoney);
    expect(WalletArt.recognize('blu by BCA Digital'), WalletArt.blu);
    expect(WalletArt.recognize('Livin’'), WalletArt.mandiri);
    expect(WalletArt.recognize('GoPay utama'), WalletArt.gopay);
    expect(WalletArt.recognize('Gaji'), isNull);
  });
  test(
    'manual art and list mode survive restart and can return to automatic',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = SettingsStore();
      await prefs.setWalletArt('a', 'ovo');
      await prefs.setWalletLayout(WalletLayout.list);
      final restored = SettingsStore();
      await restored.init();
      expect(restored.walletLayout, WalletLayout.list);
      expect(
        WalletArt.of(store.activeAccounts.first, restored.walletArt('a')),
        WalletArt.ovo,
      );
      await restored.setWalletArt('a', null);
      expect(
        WalletArt.of(store.activeAccounts.first, restored.walletArt('a')),
        WalletArt.bank,
      );
    },
  );
  testWidgets(
    'card tilts in both axes, settles, and respects disableAnimations',
    (tester) async {
      Widget scene(bool reduced) => MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const Center(
          child: SizedBox(
            width: 320,
            height: 180,
            child: WalletSurface(
              interactive: true,
              child: ColoredBox(color: Colors.blue),
            ),
          ),
        ),
      );
      await tester.pumpWidget(scene(false));
      final face = find.byType(WalletSurface);
      final transform = find.descendant(
        of: face,
        matching: find.byType(Transform),
      );
      final rest = tester.widget<Transform>(transform).transform.clone();
      final drag = await tester.startGesture(tester.getCenter(face));
      await drag.moveBy(const Offset(74, 35));
      await tester.pump();
      await drag.moveBy(const Offset(30, 14));
      await tester.pump();
      final matrix = tester.widget<Transform>(transform).transform;
      expect(matrix.entry(0, 2), isNot(closeTo(0, .01)));
      expect(matrix.entry(1, 2), isNot(closeTo(0, .01)));
      await drag.up();
      await tester.pumpAndSettle();
      expect(tester.widget<Transform>(transform).transform, rest);
      await tester.pumpWidget(scene(true));
      await tester.drag(face, const Offset(72, 47));
      await tester.pumpAndSettle();
      expect(transform, findsNothing);
    },
  );
  testWidgets(
    'ID-1 ratio stays fixed for a single wallet and carousel at different widths',
    (tester) async {
      for (final count in [1, 2]) {
        final accounts = [
          store.activeAccounts.first,
          if (count == 2)
            const Account(
              id: 'b',
              name: 'BRIZZI',
              type: 'ewallet',
              sortOrder: 1,
              archived: false,
              createdAt: 0,
            ),
        ];
        for (final width in [274.0, 372.0, 670.0]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: width,
                    child: WalletDeck(
                      key: ValueKey(count),
                      accounts: accounts,
                      store: store,
                      hidden: true,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final size = tester.getSize(find.byType(WalletSurface).first);
          expect(size.width / size.height, closeTo(85.60 / 53.98, 0.00001));
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  test(
    'stack is default and previous explicit wallet choices migrate',
    () async {
      for (final pair in [
        (null, WalletLayout.stack),
        (true, WalletLayout.carousel),
        (false, WalletLayout.list),
      ]) {
        SharedPreferences.setMockInitialValues({
          if (pair.$1 != null) 'show_cards': pair.$1!,
        });
        final settings = SettingsStore();
        await settings.init();
        expect(settings.walletLayout, pair.$2);
        await settings.setWalletLayout(WalletLayout.stack);
        final restored = SettingsStore();
        await restored.init();
        expect(restored.walletLayout, WalletLayout.stack);
      }
    },
  );

  Future<void> stack(
    WidgetTester tester, {
    Brightness brightness = Brightness.light,
    bool hidden = true,
  }) async {
    final accounts = [
      for (final id in ['DANA', 'BCA', 'Jago'])
        Account(
          id: id,
          name: id,
          type: 'bank',
          sortOrder: 0,
          archived: false,
          createdAt: 1,
        ),
    ];
    await tester.pumpWidget(
      ChangeNotifierProvider<MoneyStore>.value(
        value: store,
        child: MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Scaffold(
            body: ListView(
              children: [
                const SizedBox(height: 195),
                Center(
                  child: SizedBox(
                    width: 330,
                    child: WalletStack(
                      store: store,
                      accounts: accounts,
                      hidden: hidden,
                    ),
                  ),
                ),
                const SizedBox(height: 900),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'stack raises one card and swipe down folds it without scrolling',
    (tester) async {
      await stack(tester);
      final first = find.byKey(const ValueKey('stack-DANA'));
      final second = find.byKey(const ValueKey('stack-BCA'));
      final initial = tester.getTopLeft(second).dy;
      final size = tester.getSize(first);
      expect(size.width, closeTo(330 * .90, .01));
      expect(size.width / size.height, closeTo(WalletSize.aspect, .001));
      expect(find.textContaining('12.500'), findsNothing);
      final inspect = find.byKey(const ValueKey('inspect-card'));
      final source = tester.getTopLeft(first);
      await tester.tapAt(source + const Offset(90, 24));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 405));
      final rise = source.dy - tester.getTopLeft(inspect).dy;
      expect(rise, inInclusiveRange(size.height * .25, size.height * .32));
      final surface = find.descendant(
        of: inspect,
        matching: find.byType(WalletSurface),
      );
      expect(tester.widget<WalletSurface>(surface).lift, 0);
      expect(tester.widget<WalletSurface>(surface).tilt, Offset.zero);
      await tester.pumpAndSettle();
      expect(tester.widget<WalletSurface>(surface).lift, 1);
      expect(tester.getCenter(inspect).dx, closeTo(400, .1));
      expect(tester.getTopLeft(inspect).dy, closeTo(source.dy - 14, .1));
      expect(tester.getSize(inspect).width, closeTo(size.width, .1));
      expect(
        tester.widget<WalletSurface>(surface).tilt.distance,
        greaterThan(.2),
      );
      expect(find.byTooltip('Balik kartu'), findsOneWidget);
      await tester.drag(inspect, const Offset(235, 0));
      await tester.pumpAndSettle();
      expect(find.text('Masuk'), findsOneWidget);
      expect(find.textContaining('12.500'), findsNothing);
      await tester.tap(find.byTooltip('Balik kartu'));
      await tester.pumpAndSettle();
      expect(find.text('Masuk'), findsNothing);
      await tester.drag(inspect, const Offset(0, 120));
      await tester.pumpAndSettle();
      expect(inspect, findsNothing);
      expect(tester.getTopLeft(second).dy, closeTo(initial, .1));
      await tester.dragFrom(tester.getCenter(first), const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(second).dy, lessThan(initial));
    },
  );
  testWidgets('only the lifted balance stays bright and flips tick once', (
    tester,
  ) async {
    final haptics = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await stack(tester, hidden: false);
    double alpha(String key) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.textContaining('12.500'),
          ),
        )
        .style!
        .color!
        .a;
    expect(alpha('stack-DANA'), 1);
    await tester.tapAt(
      tester.getTopLeft(find.byKey(const ValueKey('stack-BCA'))) +
          const Offset(75, 22),
    );
    await tester.pumpAndSettle();
    expect(alpha('stack-DANA'), lessThan(.35));
    expect(alpha('stack-Jago'), lessThan(.35));
    expect(alpha('inspect-card'), 1);
    final card = find.byKey(const ValueKey('inspect-card'));
    await tester.drag(card, const Offset(35, -10));
    await tester.pumpAndSettle();
    expect(haptics, ['HapticFeedbackType.lightImpact']);
    await tester.tap(find.byTooltip('Balik kartu'));
    await tester.pumpAndSettle();
    await tester.drag(card, const Offset(235, 0));
    await tester.pumpAndSettle();
    expect(haptics, [
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.selectionClick',
    ]);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(alpha('stack-DANA'), 1);
    expect(alpha('stack-Jago'), 1);
  });

  testWidgets('motion reuses financial data and store updates refresh it', (
    tester,
  ) async {
    await stack(tester, hidden: false);
    final first = find.byKey(const ValueKey('stack-DANA'));
    await tester.tapAt(tester.getTopLeft(first) + const Offset(70, 18));
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('inspect-card'));
    final snapshot = tester
        .widget<SnapshotWidget>(
          find.descendant(
            of: find.byType(WalletStack),
            matching: find.byType(SnapshotWidget),
          ),
        )
        .controller;
    expect(snapshot.allowSnapshotting, isTrue);
    final reads = store.balanceReads;
    await tester.drag(card, const Offset(55, -18));
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(store.balanceReads, reads);
    store.updateBalance(78200);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: card, matching: find.textContaining('78.200')),
      findsOneWidget,
    );
    final months = store.monthReads;
    await tester.tap(find.byTooltip('Balik kartu'));
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(find.text('Masuk'), findsOneWidget);
    expect(store.monthReads, months + 1);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(snapshot.allowSnapshotting, isFalse);
  });

  for (final mode in Brightness.values) {
    testWidgets('inspect floats over the $mode wallet and closes', (
      tester,
    ) async {
      await stack(tester, brightness: mode);
      final first = find.byKey(const ValueKey('stack-DANA'));
      await tester.tapAt(tester.getTopLeft(first) + const Offset(70, 18));
      await tester.pumpAndSettle();
      final card = find.byKey(const ValueKey('inspect-card'));
      final scrim = find.byKey(const ValueKey('inspect-scrim'));
      expect(tester.widget<ColoredBox>(scrim).color.a, closeTo(.10, .01));
      expect(
        find.ancestor(of: scrim, matching: find.byType(BackdropFilter)),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('wallet-dialog')), findsNothing);
      expect(find.text('Aktivitas'), findsNothing);
      expect(find.byTooltip('Aktivitas'), findsOneWidget);
      expect(find.byTooltip('Balik kartu'), findsOneWidget);
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      expect(first, findsOneWidget);
    });
  }

  testWidgets(
    'both sides open activity for the selected card, not the one underneath',
    (tester) async {
      await stack(tester);
      final selected = find.byKey(const ValueKey('stack-BCA'));
      final underneath = find.byKey(const ValueKey('stack-Jago'));
      final original = tester.getRect(underneath);
      await tester.tapAt(tester.getTopLeft(selected) + const Offset(64, 22));
      await tester.pumpAndSettle();
      for (final reverse in [false, true]) {
        if (reverse) {
          await tester.tap(find.byTooltip('Balik kartu'));
          await tester.pumpAndSettle();
          expect(find.text('Masuk'), findsOneWidget);
        }
        final card = find.byKey(const ValueKey('inspect-card'));
        final activity = find.descendant(
          of: card,
          matching: find.byIcon(Icons.history_rounded),
        );
        expect(find.text('Aktivitas'), findsNothing);
        expect(find.byTooltip('Aktivitas'), findsOneWidget);
        expect(activity, findsOneWidget);
        // Compare in the row's coordinates, before the card's 3D tilt.
        final row = tester.renderObject<RenderBox>(
          find.ancestor(of: activity, matching: find.byType(Row)).first,
        );
        Offset center(Finder icon) {
          final box = tester.renderObject<RenderBox>(icon);
          return box.localToGlobal(box.size.center(Offset.zero), ancestor: row);
        }

        final history = center(activity);
        final flip = center(find.byTooltip('Balik kartu'));
        final close = center(find.byTooltip('Tutup'));
        expect(history.dy, closeTo(flip.dy, .1));
        expect(close.dy, closeTo(flip.dy, .1));
        expect(history.dx, lessThan(flip.dx));
        expect(flip.dx, lessThan(close.dx));
        expect(
          tester.getRect(card).contains(tester.getCenter(activity)),
          isTrue,
        );
        expect(tester.getRect(underneath), original);
        await tester.tap(activity);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: find.byType(AppBar), matching: find.text('BCA')),
          findsOneWidget,
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('inspection keeps the last card near its own slot', (
    tester,
  ) async {
    await stack(tester);
    final last = find.byKey(const ValueKey('stack-Jago'));
    final slot = tester.getRect(last);
    await tester.tap(last);
    await tester.pumpAndSettle();
    final card = tester.getRect(find.byKey(const ValueKey('inspect-card')));
    expect(card.top, closeTo(slot.top - 14, .1));
    expect(card.width, closeTo(slot.width, .1));
    expect(
      tester.getBottomRight(find.byTooltip('Tutup')).dy,
      lessThanOrEqualTo(card.bottom),
    );
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(tester.getRect(last), slot);
  });

  testWidgets('two fingers spread and fold the stack', (tester) async {
    await stack(tester);
    final deck = find.byType(WalletStack);
    final height = tester.getSize(deck).height;
    final center = tester.getCenter(deck);
    final left = await tester.startGesture(
      center - const Offset(36, 0),
      pointer: 3,
    );
    final right = await tester.startGesture(
      center + const Offset(36, 0),
      pointer: 4,
    );
    await right.moveBy(const Offset(58, 0));
    await tester.pumpAndSettle();
    expect(tester.getSize(deck).height, greaterThan(height * 1.8));
    await right.moveBy(const Offset(-58, 0));
    await right.up();
    await left.up();
    await tester.pumpAndSettle();
    expect(tester.getSize(deck).height, closeTo(height, .1));
  });
  testWidgets('long press and drag saves the new account order', (
    tester,
  ) async {
    await stack(tester);
    final first = find.byKey(const ValueKey('stack-DANA'));
    final drag = await tester.startGesture(
      tester.getTopLeft(first) + const Offset(120, 24),
    );
    await tester.pump(const Duration(milliseconds: 620));
    final reads = store.balanceReads;
    final top = tester.getTopLeft(first).dy;
    for (int i = 0; i < 4; i++) {
      await drag.moveBy(const Offset(0, 4));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.getTopLeft(first).dy, closeTo(top + 16, .1));
    expect(store.balanceReads, reads);
    await drag.moveBy(const Offset(0, 98));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(store.savedOrder, ['BCA', 'Jago', 'DANA']);
  });
}
