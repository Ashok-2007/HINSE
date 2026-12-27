// Smoke test: the root app builds and the Home/Join screen renders.
//
// These assertions guard the entry point and the material_ui migration. They
// intentionally avoid the geolocator platform channels (which are not present
// in a test environment) by exercising only the pure-Widget layer.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:hinse/app.dart';

void main() {
  testWidgets('Home screen renders create/join actions', (WidgetTester tester) async {
    await tester.pumpWidget(const HinseApp());
    await tester.pumpAndSettle();

    expect(find.text('HINSE'), findsOneWidget);
    expect(find.text('Create Game'), findsOneWidget);
    expect(find.text('Join Game'), findsOneWidget);
    expect(find.text('Display name'), findsOneWidget);
  });

  testWidgets('Entering a name enables the create flow path', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const HinseApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Tester');
    await tester.pump();

    // Creating with a valid name should not show the "Enter a display name" error.
    await tester.tap(find.text('Create Game'));
    // The consent dialog appears before the match is created.
    await tester.pumpAndSettle();
    expect(find.text('Safety check'), findsOneWidget);
  });
}