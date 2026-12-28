import '../data/account.dart';
import '../data/category.dart';

typedef QuickTransaction = ({
  int amount,
  String kind,
  String note,
  String? categoryId,
  String? from,
  String? to,
});

// Full tokens only. An incomplete or ambiguous number must never become
// a different amount just because a suffix or punctuation was dropped.
final _amount = RegExp(
  r'(?:^|\s)(?:rp\.?\s*)?(\d{1,3}(?:\.\d{3})+|\d+)(?:,(\d{1,2}))?\s*(rb|ribu|k|jt|juta)?(?=\s|$)',
  caseSensitive: false,
);

QuickTransaction? parseQuickTransaction(
  String input,
  List<Account> accounts,
  List<MoneyCategory> categories,
) {
  final matches = _amount.allMatches(input).toList();
  if (matches.length != 1) return null;
  final match = matches.single;
  final factor = switch (match[3]?.toLowerCase()) {
    'k' || 'rb' || 'ribu' => 1000,
    'jt' || 'juta' => 1000000,
    _ => 1,
  };
  final whole = int.tryParse(match[1]!.replaceAll('.', ''));
  if (whole == null ||
      whole > 999999999999 ~/ factor ||
      (factor == 1 && match[2] != null)) {
    return null;
  }
  final amount =
      whole * factor +
      int.parse((match[2] ?? '').padRight(2, '0')) * factor ~/ 100;
  if (amount < 1) return null;
  var note = input
      .replaceRange(match.start, match.end, ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
  final transfer = RegExp(r'^transfer\b', caseSensitive: false).hasMatch(note);
  final income = RegExp(
    r'^(masuk|pemasukan|gaji|bonus|terima|jual)\b',
    caseSensitive: false,
  ).hasMatch(note);
  final kind = transfer
      ? 'transfer'
      : income
      ? 'income'
      : 'expense';
  note = note.replaceFirst(
    RegExp(
      r'^(transfer|keluar|masuk|pemasukan|pengeluaran)\b\s*',
      caseSensitive: false,
    ),
    '',
  );
  final wallets = accounts.where((a) => !a.archived).toList()
    ..sort((a, b) => b.name.length.compareTo(a.name.length));
  String? wallet(String name) {
    final exact = wallets.where(
      (a) => a.name.toLowerCase() == name.toLowerCase(),
    );
    if (exact.isNotEmpty) return exact.length == 1 ? exact.single.id : null;
    if (const {'cash', 'tunai'}.contains(name.toLowerCase())) {
      final cash = wallets.where(
        (a) => a.type == 'cash' || a.name.toLowerCase() == 'tunai',
      );
      if (cash.length == 1) return cash.single.id;
    }
    return null;
  }

  String? from;
  String? to;
  if (transfer) {
    final parts = note.split(RegExp(r'\s+ke\s+', caseSensitive: false));
    if (parts.length != 2) return null;
    from = wallet(parts.first);
    to = wallet(parts.last);
    if (from == null || to == null || from == to) return null;
    note = '';
  } else {
    for (final name in [...wallets.map((a) => a.name), 'cash', 'tunai']) {
      if (note.toLowerCase() == name.toLowerCase() ||
          note.toLowerCase().endsWith(' ${name.toLowerCase()}')) {
        from = wallet(name);
        if (from != null) {
          note = note.substring(0, note.length - name.length).trim();
        }
        break;
      }
    }
  }
  final word = note.toLowerCase().split(' ').first;
  final label = switch (word) {
    'kopi' || 'teh' || 'minum' => 'minuman',
    'bensin' || 'parkir' || 'ojek' || 'grab' || 'gojek' => 'transport',
    'sarapan' || 'bakso' || 'nasi' => 'makan',
    'listrik' || 'internet' => 'tagihan',
    _ => word,
  };
  final category = categories
      .where(
        (c) => !c.archived && c.kind == kind && c.name.toLowerCase() == label,
      )
      .firstOrNull;
  return (
    amount: amount,
    kind: kind,
    note: note,
    categoryId: category?.id,
    from: from,
    to: to,
  );
}
