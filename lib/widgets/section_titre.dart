import 'package:material_ui/material_ui.dart';

import '../utils/theme.dart';

/// En-tête de section : un filet ambre marque le début du bloc, le titre
/// reste en casse de phrase et un sous-titre optionnel précise le contexte.
class SectionTitre extends StatelessWidget {
  const SectionTitre({
    super.key,
    required this.titre,
    this.sousTitre,
    this.icone,
    this.action,
  });

  final String titre;
  final String? sousTitre;
  final IconData? icone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 4,
          height: 22,
          margin: const EdgeInsets.only(top: 2),
          decoration: BoxDecoration(
            color: AppTheme.accentCarburant,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        if (icone != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icone, size: 20, color: theme.colorScheme.primary),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titre,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (sousTitre != null) ...[
                const SizedBox(height: 2),
                Text(
                  sousTitre!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 8), action!],
      ],
    );
  }
}
