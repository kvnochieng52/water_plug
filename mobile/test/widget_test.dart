import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:maji_connect/main.dart';

void main() {
  testWidgets('App boots to public home with search and CTA',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: WaterPlugApp()));
    await tester.pump();

    expect(find.text('WaterPlug'), findsWidgets);
    expect(find.text('Request water now'), findsOneWidget);
    expect(find.text('Recently added suppliers'), findsOneWidget);
    // Seeded supplier appears on the home rail
    expect(find.text('BlueDrop Water'), findsWidgets);
  });
}
