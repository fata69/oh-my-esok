import 'dart:convert';

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jadwal/data/account.dart';
import 'package:jadwal/data/category.dart';
import 'package:jadwal/data/money_transaction.dart';
import 'package:jadwal/state/money_inbox.dart';
import 'package:jadwal/state/money_store.dart';
import 'package:jadwal/state/settings_store.dart';
import 'package:jadwal/ui/money_icon_catalog.dart';
import 'package:jadwal/ui/wallet_deck.dart';
import 'package:jadwal/ui/wallet_surface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Ledger extends Fake with ChangeNotifier implements MoneyStore {
  final rows = <MoneyTransaction>[];
  int balanceReads = 0, monthReads = 0;
  int importBatches = 0;
  bool failImport = false;

  @override
  Future<void> addImports(List<MoneyTransaction> transactions) async {
    importBatches++;
    if (failImport) throw StateError('write failed');
    rows.addAll(transactions);
  }

  @override
  List<MoneyCategory> get expenseCategories => const [
    MoneyCategory(
      id: 'food',
      name: 'Makan',
      kind: 'expense',
      sortOrder: 0,
      archived: false,
      createdAt: 0,
    ),
  ];

  @override
  Future<bool> undoImport(String id) async {
    final n = rows.length;
    rows.removeWhere((tx) => tx.id == id && tx.autoImported);
    return rows.length < n;
  }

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
  Future<void> updateTransaction(MoneyTransaction transaction) async {
    rows[rows.indexWhere((r) => r.id == transaction.id)] = transaction;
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
    Account(
      id: 'b',
      name: 'GoPay',
      type: 'ewallet',
      sortOrder: 1,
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
            'sources': {'BRImo': 'a', 'GoPay': 'b', 'Gmail': ''},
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
  test(
    'an exact merchant learns a manual category, and undo survives a refresh',
    () async {
      const key =
          '7411dae0d6496adbdd83ccf6ff9278e1e1c1f159ed9c359f2f8447c39771dae9';
      store.rows.add(
        const MoneyTransaction(
          id: 'manual',
          amount: 25000,
          kind: 'expense',
          accountId: 'a',
          categoryId: 'food',
          date: '2026-12-01',
          createdAt: 1,
          note: "McDonald's",
        ),
      );
      entries.add({...entry('merchant'), 'merchantKey': key});
      inbox.attach(store);
      await inbox.refresh();
      expect(inbox.failed, isFalse);
      final tx = store.rows.last;
      expect(tx.categoryId, 'food');
      expect(tx.merchantKey, key);
      expect(tx.autoImported, isTrue);
      expect(inbox.imported.value?.id, tx.id);
      expect(await inbox.undoImport(tx.id), isTrue);
      expect(await inbox.undoImport(tx.id), isFalse);
      await inbox.refresh();
      expect(store.rows.single.id, 'manual');
      expect(inbox.imported.value, isNull);
    },
  );

  test('a failed import leaves notices pending for a single retry', () async {
    store.failImport = true;
    entries.addAll([entry('x'), entry('y', amount: 52333)]);
    inbox.attach(store);
    await inbox.refresh();
    expect(inbox.failed, isTrue);
    expect(entries, hasLength(2));
    expect(store.rows, isEmpty);
    expect(inbox.imported.value, isNull);
    store.failImport = false;
    await inbox.refresh();
    expect(inbox.failed, isFalse);
    expect(entries, isEmpty);
    expect(store.rows, hasLength(2));
    expect(inbox.imported.value?.id, 'notice-y');
  });

  test('serializes listener events, keeps date and never replays an acknowledged ID', () async {
    entries.addAll([entry('1'), entry('2', amount: 85000, kind: 'income')]);
    inbox.attach(store);
    await Future.wait([inbox.refresh(), inbox.refresh()]);
    expect(inbox.failed, isFalse);
    expect(store.importBatches, 1);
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
  test(
    'one confirmation consolidates opposite notices across mapped wallets',
    () async {
      entries.addAll([
        entry('bank'),
        entry(
          'topup',
          kind: 'income',
          source: 'GoPay',
          wallet: 'b',
          review: true,
        ),
      ]);
      inbox.attach(store);
      await inbox.refresh();
      expect(store.rows, isEmpty);
      final pair = inbox.matches['notice-bank']!;
      expect(pair.posted, isFalse);
      await Future.wait([
        inbox.confirmTransfer(pair),
        inbox.confirmTransfer(pair),
      ]);
      expect(inbox.failed, isFalse);
      expect(store.rows.single.isTransfer, isTrue);
      expect(store.rows.single.accountId, 'a');
      expect(store.rows.single.toAccountId, 'b');
      expect(entries, isEmpty);
    },
  );
  test('a late second notice converts the imported transaction only on confirmation', () async {
    entries.add(entry('debit'));
    inbox.attach(store);
    await inbox.refresh();
    expect(store.rows.single.isExpense, isTrue);
    entries.add(entry('credit', kind: 'income', source: 'GoPay', wallet: 'b'));
    await inbox.refresh();
    final pair = inbox.matches['notice-credit']!;
    expect(pair.posted, isTrue);
    expect(store.rows.single.isExpense, isTrue);
    await inbox.confirmTransfer(pair);
    expect(store.rows.single.id, 'notice-debit');
    expect(store.rows.single.isTransfer, isTrue);
    expect(store.rows.single.toAccountId, 'b');
  });
  test('ambiguous and untrusted transfer candidates stay separate', () {
    final a = entry('a');
    final b = entry('b', kind: 'income', source: 'GoPay', wallet: 'b');
    for (final rows in [
      [a, b, entry('third')],
      [
        a,
        {...b, 'at': (b['at'] as int) + 120001},
      ],
      [
        a,
        {...b, 'source': 'Gmail'},
      ],
      [
        a,
        {...b, 'wallet': 'a'},
      ],
      [
        a,
        {...b, 'amount': 1},
      ],
    ]) {
      expect(
        transferMatches(
          rows.map(MoneyNotice.fromJson).toList(),
          [],
          {'BRImo': 'a', 'GoPay': 'b', 'Gmail': 'b'},
          {'a', 'b'},
        ),
        isEmpty,
      );
    }
  });
  test('revoked access holds pending events', () async {
    granted = false;
    entries.add(entry('pending'));
    inbox.attach(store);
    await inbox.refresh();
    expect(store.rows, isEmpty);
    expect(inbox.pending, hasLength(1));
  });
  test('one choice per brand keeps legacy selections on renamed wallets', () {
    expect(WalletArt.bca.label, 'BCA');
    expect(WalletArt.mandiri.label, 'Mandiri');
    expect(WalletArt.jago.label, 'Jago');
    for (final old in const {
      'bcaGold': WalletArt.bca,
      'bcaPlatinum': WalletArt.bca,
      'mandiriPriority': WalletArt.mandiri,
      'jagoDigital': WalletArt.jago,
    }.entries) {
      expect(WalletArt.values.map((art) => art.name), isNot(contains(old.key)));
      expect(WalletArt.of(store.activeAccounts.first, old.key), old.value);
    }
  });
  test('card recognition prioritizes payment products over the bank name', () {
    expect(WalletArt.recognize('BCA Platinum'), WalletArt.bca);
    expect(WalletArt.recognize('Jago Digital'), WalletArt.jago);
    expect(WalletArt.recognize('Mandiri Prioritas'), WalletArt.mandiri);
    expect(WalletArt.recognize('BCA Flazz'), WalletArt.flazz);
    expect(WalletArt.recognize('Mandiri e-money'), WalletArt.emoney);
    expect(WalletArt.recognize('blu by BCA Digital'), WalletArt.blu);
    expect(WalletArt.recognize('Livin’'), WalletArt.mandiri);
    expect(WalletArt.recognize('GoPay utama'), WalletArt.gopay);
    expect(WalletArt.recognize('Go-Pay'), WalletArt.gopay);
    expect(WalletArt.recognize('bluDebit'), WalletArt.blu);
    expect(WalletArt.recognize('BNI TapCash'), WalletArt.tapcash);
    expect(WalletArt.recognize('BRI BRIZZI'), WalletArt.brizzi);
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
  test('balance ink contrasts with the base of each card in both themes', () {
    for (final art in WalletArt.values) {
      for (final brightness in Brightness.values) {
        final base = art.palette(brightness).start.computeLuminance();
        final ink = art.ink.computeLuminance();
        final ratio = (base + .05) / (ink + .05);
        expect(
          ratio > 1 ? ratio : 1 / ratio,
          greaterThanOrEqualTo(4.5),
          reason: art.label,
        );
      }
    }
  });

  testWidgets('wallet designs paint at phone width and respect custom icons', (
    tester,
  ) async {
    store.updateBalance(1234567890);
    Future<void> paint(WalletArt art, {String? icon}) async {
      final account = Account(
        id: art.name,
        name: art.label,
        type: 'bank',
        sortOrder: 0,
        archived: false,
        createdAt: 0,
        iconKey: icon,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<MoneyStore>.value(
          value: store,
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  child: WalletStack(
                    store: store,
                    accounts: [account],
                    hidden: false,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: art.name);
      expect(find.text(art.label), findsOneWidget);
    }

    for (final art in WalletArt.values) {
      if (art.aliases.isEmpty) continue;
      expect(WalletArt.recognize(art.label), art);
      await paint(art);
    }
    await paint(WalletArt.gopay);
    expect(find.byType(WalletIconView), findsNothing);
    await paint(WalletArt.gopay, icon: 'savings');
    expect(find.byType(WalletIconView), findsOneWidget);
    expect(find.byIcon(Icons.savings_outlined), findsOneWidget);
  });

  test('night palettes brighten the edge and keep white balances readable', () {
    for (final art in WalletArt.values) {
      final day = art.palette(Brightness.light);
      final night = art.palette(Brightness.dark);
      expect(day, (start: art.start, end: art.end, accent: art.accent));
      if (const {
        WalletArt.gopay,
        WalletArt.digital,
        WalletArt.cash,
        WalletArt.bank,
      }.contains(art)) {
        final contrast = 1.05 / (night.start.computeLuminance() + .05);
        expect(contrast, greaterThanOrEqualTo(4.5), reason: art.name);
        expect(
          night.end.computeLuminance(),
          greaterThan(day.end.computeLuminance()),
          reason: art.name,
        );
      } else {
        expect(night, day, reason: art.name);
      }
    }
  });

  testWidgets(
    'resting cards retain their pigment when switching to dark mode',
    (tester) async {
      const capture = ValueKey('card-color');
      final base = WalletArt.gopay.palette(Brightness.dark).start;
      Future<int?> sample(Brightness brightness) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Center(
              child: RepaintBoundary(
                key: capture,
                child: SizedBox(
                  width: 200,
                  height: 126,
                  child: WalletSurface(child: ColoredBox(color: base)),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(capture),
        );
        return tester.runAsync(() async {
          final image = await boundary.toImage();
          try {
            final rgba = (await image.toByteData())!;
            return rgba.getUint32((20 * image.width + 30) * 4) >> 8;
          } finally {
            image.dispose();
          }
        });
      }

      final pigment = base.toARGB32() & 0xffffff;
      final lit = await sample(Brightness.light);
      expect(lit, isNotNull);
      expect(lit, isNot(pigment));
      expect(await sample(Brightness.dark), pigment);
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

  for (final hidden in [false, true]) {
    testWidgets('daily spending chart follows amount privacy hidden=$hidden', (
      tester,
    ) async {
      store.rows.add(
        const MoneyTransaction(
          id: 'day',
          amount: 14500,
          kind: 'expense',
          accountId: 'DANA',
          date: '2026-12-28',
          createdAt: 1,
        ),
      );
      await stack(tester, hidden: hidden);
      await tester.tapAt(
        tester.getTopLeft(find.byKey(const ValueKey('stack-DANA'))) +
            const Offset(62, 19),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Catat transaksi'), findsOneWidget);
      await tester.tap(find.byTooltip('Balik kartu'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('wallet-days')),
        hidden ? findsNothing : findsOneWidget,
      );
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();
    });
  }
  test('favorite wallet and alert settings survive restart', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsStore();
    await settings.setBillAlerts(false);
    await settings.setFavoriteWallet('favorite');
    final restored = SettingsStore();
    await restored.init();
    expect(restored.billAlerts, isFalse);
    expect(restored.favoriteWallet, 'favorite');
    await restored.setFavoriteWallet(null);
    expect(restored.favoriteWallet, isNull);
  });

  for (final flipped in [false, true]) {
    testWidgets('one 3D card flies to activity and back (flipped=$flipped)', (
      tester,
    ) async {
      await stack(tester, hidden: false);
      await tester.tapAt(
        tester.getTopLeft(find.byKey(const ValueKey('stack-DANA'))) +
            const Offset(65, 18),
      );
      await tester.pumpAndSettle();
      if (flipped) {
        await tester.tap(find.byTooltip('Balik kartu'));
        await tester.pumpAndSettle();
      }

      final flying = find.byWidgetPredicate(
        (w) => w is WalletSurface && w.lift > 0 && w.lift < 1,
      );
      Future<void> verifyFlight() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(flying, findsOneWidget);
        final size = tester.getSize(flying);
        expect(size.width / size.height, closeTo(WalletSize.aspect, .002));
        await tester.pumpAndSettle();
        expect(flying, findsNothing);
      }

      await tester.tap(find.byKey(const ValueKey('inspect-card')));
      await verifyFlight();
      expect(find.textContaining('Aktivitas ·'), findsOneWidget);
      await tester.pageBack();
      await verifyFlight();
      expect(find.byTooltip('Tutup'), findsOneWidget);
      expect(find.text('Masuk'), flipped ? findsOneWidget : findsNothing);
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();
    });
  }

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
