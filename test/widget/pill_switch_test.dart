import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/core/theme/app_theme.dart';
import 'package:money_mate/shared/widgets/pill_switch.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required String? selected,
    ValueChanged<String>? onChanged,
    double width = 360,
    double textScale = 1,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: PillSwitch<String>(
                segments: const [
                  ButtonSegment(
                    value: 'a',
                    label: Text('Personal'),
                    icon: Icon(Icons.person),
                  ),
                  ButtonSegment(value: 'b', label: Text('Shared household')),
                  ButtonSegment(value: 'c', label: Text('Off'), enabled: false),
                ],
                selected: selected,
                onChanged: onChanged,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('reports a new choice, not the current or a disabled one', (
    tester,
  ) async {
    final chosen = <String>[];
    await pump(tester, selected: 'a', onChanged: chosen.add);

    await tester.tap(find.text('Personal'));
    await tester.tap(find.text('Off'), warnIfMissed: false);
    expect(chosen, isEmpty);

    await tester.tap(find.text('Shared household'));
    expect(chosen, ['b']);
  });

  testWidgets('the pill sits behind the selected segment', (tester) async {
    await pump(tester, selected: 'b', onChanged: (_) {});
    final pill = find.byType(FractionallySizedBox);
    expect(
      tester.getCenter(pill).dx,
      closeTo(tester.getCenter(find.text('Shared household')).dx, 1),
    );

    // Nothing chosen yet: no pill.
    await pump(tester, selected: null, onChanged: (_) {});
    expect(pill, findsNothing);
  });

  testWidgets('announces the selected and disabled segments', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, selected: 'a', onChanged: (_) {});
    expect(
      tester.getSemantics(find.text('Personal')),
      containsSemantics(isSelected: true, isButton: true, isEnabled: true),
    );
    expect(
      tester.getSemantics(find.text('Off')),
      containsSemantics(isSelected: false, isButton: true, isEnabled: false),
    );
    handle.dispose();
  });

  testWidgets('fits a narrow phone with a large font', (tester) async {
    await pump(
      tester,
      selected: 'a',
      onChanged: (_) {},
      width: 260,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });
}
