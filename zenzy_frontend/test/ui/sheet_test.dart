import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/ui/components.dart';
import 'package:zenzy_frontend/ui/nav.dart';

void main() {
  testWidgets('a sheet that opens another screen is gone when the user comes back', (tester) async {
    await tester.pumpWidget(MaterialApp(navigatorKey: Nav.key, home: const Text('home')));
    showSheet<void>((context, _) => GestureDetector(
          onTap: () {
            closeSheet(context);
            Nav.key.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Text('form')));
          },
          child: const Text('choose'),
        ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('choose'));
    await tester.pumpAndSettle();
    expect(find.text('form'), findsOneWidget);
    Nav.key.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.text('choose'), findsNothing);
  });
}
