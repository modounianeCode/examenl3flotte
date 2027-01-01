import 'package:examenl3flotte/widgets/badge_statut.dart';
import 'package:examenl3flotte/widgets/message_erreur.dart';
import 'package:examenl3flotte/utils/constantes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('MessageErreur affiche le message fourni', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: MessageErreur(message: 'Erreur réseau')),
      ),
    );
    expect(find.text('Erreur réseau'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
  });

  testWidgets('MessageErreur vide ne rend rien', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: MessageErreur()),
      ),
    );
    expect(find.byIcon(Icons.error_outline), findsNothing);
  });

  testWidgets('BadgeStatut affiche le libellé du statut', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BadgeStatut(statut: Constantes.statutValide),
        ),
      ),
    );
    expect(find.text('Validé'), findsOneWidget);
  });
}
