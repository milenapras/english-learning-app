import 'package:flutter_test/flutter_test.dart';
import 'package:english_learning_app/app.dart';

void main() {
  testWidgets('Application starts successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const EnglishLearningApp());

    expect(find.text('English Learning'), findsOneWidget);
    expect(find.text('Твой английский'), findsOneWidget);
  });
}