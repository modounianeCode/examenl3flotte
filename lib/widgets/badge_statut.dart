import 'package:material_ui/material_ui.dart';

import '../utils/constantes.dart';

/// Badge coloré affichant le statut d'un bon (créé, en attente, validé, rejeté).
class BadgeStatut extends StatelessWidget {
  const BadgeStatut({super.key, required this.statut, this.compact = false});

  final String statut;
  final bool compact;

  static MaterialColor couleurPour(String statut) {
    switch (statut) {
      case Constantes.statutValide:
        return Colors.green;
      case Constantes.statutRejete:
        return Colors.red;
      case Constantes.statutEnAttente:
        return Colors.orange;
      case Constantes.statutCree:
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleur = couleurPour(statut);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: couleur.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: couleur.shade200),
      ),
      child: Text(
        Constantes.libelleStatut(statut),
        style:
            (compact ? theme.textTheme.labelSmall : theme.textTheme.labelMedium)
                ?.copyWith(
                  color: couleur.shade800,
                  fontWeight: FontWeight.w700,
                ),
      ),
    );
  }
}
