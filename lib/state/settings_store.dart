import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/gemini_model_catalog.dart';
import '../util/sound_library.dart';

enum WalletLayout { stack, carousel, list }

enum NoteSort {
  edited('Terakhir diedit'),
  newest('Terbaru dibuat'),
  oldest('Terlama dibuat'),
  title('Judul A–Z');

  const NoteSort(this.label);
  final String label;
}

class SettingsStore extends ChangeNotifier {
  static const _themeKey = 'theme_mode';
  static const _leadEnabledKey = 'lead_enabled';
  static const _leadMinutesKey = 'lead_minutes';
  static const _hideAmountsKey = 'hide_amounts';
  static const _soundEnabledKey = 'sound_enabled';
  static const _soundUpKey = 'sound_up_id';
  static const _soundDownKey = 'sound_down_id';
  static const _soundReminderKey = 'sound_reminder_id';
  static const _soundCheckKey = 'sound_check_id';
  static const _soundUncheckKey = 'sound_uncheck_id';
  static const _soundCompleteKey = 'sound_complete_id';
  static const _soundDoneLegacyKey = 'sound_done_id';
  static const _soundImportsKey = 'sound_imports';
  static const _aiApiKey = 'ai_api_key';
  static const _aiModelKey = 'ai_model';
  static const _notesGridKey = 'notes_grid';
  static const _noteSortKey = 'note_sort';

  /// Alias model yang tidak ikut mati saat Google mempensiunkan versi tertentu.
  static const defaultAiModel = 'gemini-3.5-flash';

  ThemeMode _themeMode = ThemeMode.system;
  bool _billAlerts = true;
  bool get billAlerts => _billAlerts;
  Future<void> setBillAlerts(bool value) async {
    await (await SharedPreferences.getInstance()).setBool('bill_alerts', value);
    _billAlerts = value;
    notifyListeners();
  }

  bool _leadEnabled = true;
  int _leadMinutes = 60;
  bool _hideAmounts = false;
  final _walletArt = <String, String>{};
  String? walletArt(String id) => _walletArt[id];
  WalletLayout _walletLayout = WalletLayout.stack;
  WalletLayout get walletLayout => _walletLayout;

  Future<void> setWalletLayout(WalletLayout layout) async {
    _walletLayout = layout;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(
      'wallet_layout',
      layout.name,
    );
  }

  Future<void> setWalletArt(String id, String? value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      _walletArt.remove(id);
      await prefs.remove('wallet_art_$id');
    } else {
      _walletArt[id] = value;
      await prefs.setString('wallet_art_$id', value);
    }
    notifyListeners();
  }

  String? _favoriteWallet;
  String? get favoriteWallet => _favoriteWallet;
  Future<void> setFavoriteWallet(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove('favorite_wallet');
    } else {
      await prefs.setString('favorite_wallet', id);
    }
    _favoriteWallet = id;
    notifyListeners();
  }

  String? _lastWallet;
  String? get lastWallet => _lastWallet;
  final _reserves = <String, int>{};
  int reserveFor(String id) => _reserves[id] ?? 0;

  Future<void> rememberWallet(String id) async {
    _lastWallet = id;
    await (await SharedPreferences.getInstance()).setString('last_wallet', id);
  }

  Future<void> setReserve(String id, int amount) async {
    if (amount < 0) throw ArgumentError.value(amount);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setInt('reserve_$id', amount)) {
      throw StateError('Gagal menyimpan dana cadangan.');
    }
    _reserves[id] = amount;
    notifyListeners();
  }

  bool _soundEnabled = true;
  String _soundUpId = SoundLibrary.builtIn[0].id;
  String _soundDownId = SoundLibrary.builtIn[3].id;
  String _soundReminderId = SoundLibrary.builtIn[0].id;
  String _soundCheckId = SoundLibrary.builtIn[1].id;
  String _soundUncheckId = SoundLibrary.builtIn[2].id;
  String _soundCompleteId = SoundLibrary.builtIn[0].id;
  List<SoundOption> _importedSounds = const [];
  String _aiKey = '';
  String _aiModel = defaultAiModel;
  bool _notesGrid = true;
  NoteSort _noteSort = NoteSort.edited;

  ThemeMode get themeMode => _themeMode;
  bool get leadEnabled => _leadEnabled;
  int get leadMinutes => _leadMinutes;
  bool get hideAmounts => _hideAmounts;
  bool get soundEnabled => _soundEnabled;
  bool get notesGrid => _notesGrid;
  NoteSort get noteSort => _noteSort;

  List<SoundOption> get allSounds => [
    ...SoundLibrary.builtIn,
    ..._importedSounds,
  ];

  SoundOption get soundUp => SoundLibrary.resolve(
    _soundUpId,
    _importedSounds,
    fallback: SoundLibrary.builtIn[0],
  );

  SoundOption get soundDown => SoundLibrary.resolve(
    _soundDownId,
    _importedSounds,
    fallback: SoundLibrary.builtIn[3],
  );

  SoundOption get soundReminder => SoundLibrary.resolve(
    _soundReminderId,
    _importedSounds,
    fallback: SoundLibrary.builtIn[0],
  );

  SoundOption get soundCheck => SoundLibrary.resolve(
    _soundCheckId,
    _importedSounds,
    fallback: SoundLibrary.builtIn[1],
  );

  SoundOption get soundUncheck => SoundLibrary.resolve(
    _soundUncheckId,
    _importedSounds,
    fallback: SoundLibrary.builtIn[2],
  );

  SoundOption get soundComplete => SoundLibrary.resolve(
    _soundCompleteId,
    _importedSounds,
    fallback: SoundLibrary.builtIn[0],
  );

  String get aiKey => _aiKey;
  String get aiModel => _aiModel;
  bool get aiReady => _aiKey.trim().isNotEmpty;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    switch (prefs.getString(_themeKey)) {
      case 'light':
        _themeMode = ThemeMode.light;
      case 'dark':
        _themeMode = ThemeMode.dark;
      default:
        _themeMode = ThemeMode.system;
    }
    _billAlerts = prefs.getBool('bill_alerts') ?? true;
    _leadEnabled = prefs.getBool(_leadEnabledKey) ?? true;
    _leadMinutes = prefs.getInt(_leadMinutesKey) ?? 60;
    _favoriteWallet = prefs.getString('favorite_wallet');
    _lastWallet = prefs.getString('last_wallet');
    _walletLayout =
        WalletLayout.values
            .where((mode) => mode.name == prefs.getString('wallet_layout'))
            .firstOrNull ??
        switch (prefs.getBool('show_cards')) {
          true => WalletLayout.carousel,
          false => WalletLayout.list,
          null => WalletLayout.stack,
        };
    for (final k in prefs.getKeys().where(
      (key) => key.startsWith('wallet_art_'),
    )) {
      _walletArt[k.substring('wallet_art_'.length)] = prefs.getString(k) ?? '';
    }
    for (final key in prefs.getKeys().where((k) => k.startsWith('reserve_'))) {
      _reserves[key.substring('reserve_'.length)] = prefs.getInt(key) ?? 0;
    }
    _hideAmounts = prefs.getBool(_hideAmountsKey) ?? false;
    _soundEnabled = prefs.getBool(_soundEnabledKey) ?? true;
    _soundUpId = prefs.getString(_soundUpKey) ?? _soundUpId;
    _soundDownId = prefs.getString(_soundDownKey) ?? _soundDownId;
    _soundReminderId = prefs.getString(_soundReminderKey) ?? _soundReminderId;
    _soundCheckId =
        prefs.getString(_soundCheckKey) ??
        prefs.getString(_soundDoneLegacyKey) ??
        _soundCheckId;
    _soundUncheckId = prefs.getString(_soundUncheckKey) ?? _soundUncheckId;
    _soundCompleteId = prefs.getString(_soundCompleteKey) ?? _soundCompleteId;
    _importedSounds = _decodeImports(prefs.getString(_soundImportsKey));
    _aiKey = prefs.getString(_aiApiKey) ?? '';
    _notesGrid = prefs.getBool(_notesGridKey) ?? true;
    final savedSort = prefs.getString(_noteSortKey);
    _noteSort = NoteSort.values.firstWhere(
      (sort) => sort.name == savedSort,
      orElse: () => NoteSort.edited,
    );
    _aiModel =
        GeminiModelCatalog.canonicalId(prefs.getString(_aiModelKey) ?? '') ??
        defaultAiModel;
    notifyListeners();
  }

  Future<void> setNotesGrid(bool value) async {
    if (_notesGrid == value) return;
    _notesGrid = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_notesGridKey, value);
  }

  Future<void> setNoteSort(NoteSort value) async {
    if (_noteSort == value) return;
    _noteSort = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_noteSortKey, value.name);
  }

  Future<void> setAiKey(String value) async {
    if (_aiKey == value) return;
    _aiKey = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_aiApiKey, value);
  }

  Future<void> setAiModel(String value) async {
    final model = value.trim().isEmpty
        ? defaultAiModel
        : GeminiModelCatalog.canonicalId(value);
    if (model == null) {
      throw const GeminiModelCatalogException('ID model Gemini tidak valid.');
    }
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_aiModelKey) != model &&
        !await prefs.setString(_aiModelKey, model)) {
      throw const GeminiModelCatalogException('Model Gemini gagal disimpan.');
    }
    if (_aiModel == model) return;
    _aiModel = model;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
  }

  Future<void> setLeadEnabled(bool enabled) async {
    if (_leadEnabled == enabled) return;
    _leadEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_leadEnabledKey, enabled);
  }

  Future<void> setLeadMinutes(int minutes) async {
    if (_leadMinutes == minutes) return;
    _leadMinutes = minutes;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_leadMinutesKey, minutes);
  }

  Future<void> setHideAmounts(bool value) async {
    if (_hideAmounts == value) return;
    _hideAmounts = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hideAmountsKey, value);
  }

  Future<void> setSoundEnabled(bool value) async {
    if (_soundEnabled == value) return;
    _soundEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_soundEnabledKey, value);
  }

  Future<void> setSoundUp(String id) async {
    if (_soundUpId == id) return;
    _soundUpId = id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_soundUpKey, id);
  }

  Future<void> setSoundDown(String id) async {
    if (_soundDownId == id) return;
    _soundDownId = id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_soundDownKey, id);
  }

  Future<void> setSoundReminder(String id) async {
    if (_soundReminderId == id) return;
    _soundReminderId = id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_soundReminderKey, id);
  }

  Future<void> setSoundCheck(String id) async {
    if (_soundCheckId == id) return;
    _soundCheckId = id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_soundCheckKey, id);
  }

  Future<void> setSoundUncheck(String id) async {
    if (_soundUncheckId == id) return;
    _soundUncheckId = id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_soundUncheckKey, id);
  }

  Future<void> setSoundComplete(String id) async {
    if (_soundCompleteId == id) return;
    _soundCompleteId = id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_soundCompleteKey, id);
  }

  Future<void> addImportedSound(SoundOption option) async {
    if (_importedSounds.any((item) => item.id == option.id)) return;
    _importedSounds = [..._importedSounds, option];
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _soundImportsKey,
      jsonEncode(_importedSounds.map((item) => item.toJson()).toList()),
    );
  }

  List<SoundOption> _decodeImports(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, Object?>>()
          .map(SoundOption.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }
}
