import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mequieroir/screens/landing_view.dart';

// Se prueba LandingView de forma aislada porque SalimosHome depende de una
// sesión de Supabase ya inicializada (Supabase.instance.client) — probar la
// app completa requiere un proyecto Supabase real, ver README.
void main() {
  testWidgets('LandingView muestra el slogan y las acciones principales', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LandingView(
            nameController: TextEditingController(),
            codeController: TextEditingController(),
            busy: false,
            error: null,
            onCreateRoom: () {},
            onJoinRoom: () {},
          ),
        ),
      ),
    );

    expect(find.text('Me quiero ir'), findsOneWidget);
    expect(
      find.text('Avisá cuando te quieras tomar el palo.'),
      findsOneWidget,
    );
    expect(find.text('Crear grupo'), findsOneWidget);
    expect(find.text('Unirme'), findsOneWidget);
  });

  testWidgets('LandingView muestra el mensaje de error cuando se lo pasan', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LandingView(
            nameController: TextEditingController(),
            codeController: TextEditingController(),
            busy: false,
            error: 'Poné tu nombre.',
            onCreateRoom: () {},
            onJoinRoom: () {},
          ),
        ),
      ),
    );

    expect(find.text('Poné tu nombre.'), findsOneWidget);
  });
}
