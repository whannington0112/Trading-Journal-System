import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/main.dart';

void main() {
  testWidgets('shows the app title and sample trades', (tester) async {
    await tester.pumpWidget(const TradeJournalApp());
    expect(find.text('Trade Journal'), findsOneWidget);
    expect(find.text('EUR/USD'), findsOneWidget);
  });

    testWidgets('opens the add trade form', (tester) async {
    await tester.pumpWidget(const TradeJournalApp());
    await tester.tap(find.text('Add trade'));
    await tester.pumpAndSettle();
    expect(find.text('New trade'), findsOneWidget);
  });

  
}