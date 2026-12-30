import 'package:material_ui/material_ui.dart';

/// Bandeau d'erreur lisible, affiché uniquement si un message est fourni.
class MessageErreur extends StatelessWidget {
  const MessageErreur({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final texte = message;
    if (texte == null || texte.isEmpty) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: scheme.onErrorContainer, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texte,
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}
