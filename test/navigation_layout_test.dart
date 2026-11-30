import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:margin/shared/components/bottom_nav.dart';

void main() {
  testWidgets('navigation fits a narrow phone and opens capture', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var captured = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        bottomNavigationBar: MarginBottomNav(
          currentIndex: 0,
          onTabSelected: (_) {},
          onCaptureTap: () => captured = true,
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.add_rounded));
    expect(captured, isTrue);
  });
}
