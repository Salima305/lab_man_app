import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:frontend/app.dart';

void main() {
  testWidgets('LabFlow app displays login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: LabFlowApp()));

    await tester.pumpAndSettle();

    expect(find.text('LabFlow'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });
}
