import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/settings_store.dart';
import '../util/format.dart';

extension AmountPrivacy on BuildContext {
  bool get amountsHidden => watch<SettingsStore?>()?.hideAmounts ?? false;
  String get maskedAmount => '••••••';
  String money(int amount) => amountsHidden ? maskedAmount : rupiahText(amount);
}
