import 'package:evently_mobile/main.dart' as app;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('discover, save event, see favorites, open details', (
    tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle();
    expect(find.text('Выходи\nза привычное.'), findsOneWidget);
    if (find.byTooltip('Убрать из избранного').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('Убрать из избранного').first);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.byTooltip('В избранное').first);
    await tester.tap(find.byTooltip('В избранное').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Избранное'));
    await tester.pumpAndSettle();
    expect(find.text('Design & Coffee'), findsWidgets);
    await tester.tap(find.text('Design & Coffee').first);
    await tester.pumpAndSettle();
    expect(find.text('О событии'), findsOneWidget);
    expect(
      find.byType(FilledButton),
      findsNothing,
    ); // No fake ticket purchase flow.
  });
}
