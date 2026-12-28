import 'package:flutter/gestures.dart' show DeviceGestureSettings;
import 'package:flutter_test/flutter_test.dart';
import 'package:jadwal/ui/swipe_actions.dart';
import 'package:jadwal/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'row actions keep calendar paging and taps; swiping alone never deletes',
    (tester) async {
      var page = 0, taps = 0, deletes = 0;
      const row = ValueKey('test-row');
      await tester.pumpWidget(
        MaterialApp(
          theme: EsokTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              gestureSettings: const DeviceGestureSettings(touchSlop: 8),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: PageView(
              onPageChanged: (index) => page = index,
              children: [
                Center(
                  child: SizedBox(
                    width: 360,
                    child: SwipeActions(
                      key: row,
                      inPager: true,
                      actions: [
                        RowAction('Ubah', Icons.edit, () => taps++),
                        RowAction(
                          'Hapus',
                          Icons.delete,
                          () => deletes++,
                          destructive: true,
                        ),
                      ],
                      child: ListTile(
                        title: const Text('Meeting'),
                        onTap: () => taps++,
                      ),
                    ),
                  ),
                ),
                const Center(child: Text('Besok')),
              ],
            ),
          ),
        ),
      );
      final target = find.byKey(row);
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(find.byTooltip('Hapus'), findsNothing);
      final right = tester.getCenter(target) + const Offset(135, 0);
      // Small steps let the surrounding PageView compete for the drag.
      final finger = await tester.startGesture(right);
      for (var i = 0; i < 22; i++) {
        await finger.moveBy(const Offset(-8, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(page, 0);
      expect(deletes, 0);
      expect(find.byTooltip('Hapus'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Hapus'), findsNothing);
      await tester.dragFrom(right, const Offset(-160, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Hapus'));
      await tester.pumpAndSettle();
      expect(deletes, 1);
      expect(taps, 1);
      await tester.fling(target, const Offset(-500, 0), 1300);
      await tester.pumpAndSettle();
      expect(page, 1);
      expect(deletes, 1);
    },
  );
}
