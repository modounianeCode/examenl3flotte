import 'package:material_ui/material_ui.dart';

import '../../database/conducteur_dao.dart';
import '../../models/conducteur.dart';
import '../../services/sync_service.dart';
import '../../widgets/champ_texte.dart';
import '../../widgets/message_erreur.dart';

/// Formulaire d'ajout ou de modification d'un conducteur.
class FormConducteurScreen extends StatefulWidget {
  FormConducteurScreen({super.key, ConducteurDao? conducteurDao, this.conducteur})
      : conducteurDao = conducteurDao ?? ConducteurDao();

  final ConducteurDao conducteurDao;
  final Conducteur? conducteur;

  @override
  State<FormConducteurScreen> createState() => _FormConducteurScreenState();
}

class _FormConducteurScreenState extends State<FormConducteurScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomController;
  late final TextEditingController _prenomController;
  late final TextEditingController _telephoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _permisController;

  bool _chargement = false;
  String? _erreur;

  bool get _estModification => widget.conducteur != null;

  @override
  void initState() {
    super.initState();
    final conducteur = widget.conducteur;
    _nomController = TextEditingController(text: conducteur?.nom ?? '');
    _prenomController = TextEditingController(text: conducteur?.prenom ?? '');
    _telephoneController =
        TextEditingController(text: conducteur?.telephone ?? '');
    _emailController = TextEditingController(text: conducteur?.email ?? '');
    _permisController =
        TextEditingController(text: conducteur?.numeroPermis ?? '');
  }

  @override
  void dispose() {
    _nomController.dispose();
    _prenomController.dispose();
    _telephoneController.dispose();
    _emailController.dispose();
    _permisController.dispose();
    super.dispose();
  }

  String? _obligatoire(String? valeur, String libelle) {
    if ((valeur ?? '').trim().isEmpty) return '$libelle est obligatoire.';
    return null;
  }

  String? _validerTelephone(String? valeur) {
    final telephone = (valeur ?? '').trim();
    if (telephone.isEmpty) return 'Le téléphone est obligatoire.';
    if (telephone.replaceAll(RegExp(r'[^0-9+]'), '').length < 8) {
      return 'Numéro de téléphone invalide.';
    }
    return null;
  }

  String? _validerEmail(String? valeur) {
    final email = (valeur ?? '').trim();
    if (email.isEmpty) return 'L\'adresse e-mail est obligatoire.';
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!regex.hasMatch(email)) return 'Adresse e-mail invalide.';
    return null;
  }

  Future<void> _enregistrer() async {
    if (_chargement) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _chargement = true;
      _erreur = null;
    });

    try {
      final permis = _permisController.text.trim();
      final donnees = Conducteur(
        id: widget.conducteur?.id,
        nom: _nomController.text.trim(),
        prenom: _prenomController.text.trim(),
        telephone: _telephoneController.text.trim(),
        email: _emailController.text.trim().toLowerCase(),
        numeroPermis: permis.isEmpty ? null : permis,
      );

      if (_estModification) {
        await widget.conducteurDao.modifier(donnees);
      } else {
        await widget.conducteurDao.inserer(donnees);
      }
      SyncService.lancerEnArrierePlan();

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = _estModification
            ? 'Impossible de modifier le conducteur. Réessayez.'
            : 'Impossible d\'ajouter le conducteur. Réessayez.';
        _chargement = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _estModification ? 'Modifier le conducteur' : 'Nouveau conducteur',
        ),
      ),
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_erreur != null) ...[
                        MessageErreur(message: _erreur),
                        const SizedBox(height: 16),
                      ],
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              ChampTexte(
                                controller: _prenomController,
                                label: 'Prénom',
                                prefixIcon: Icons.badge_outlined,
                                textCapitalization: TextCapitalization.words,
                                validator: (v) => _obligatoire(v, 'Le prénom'),
                                enabled: !_chargement,
                              ),
                              const SizedBox(height: 14),
                              ChampTexte(
                                controller: _nomController,
                                label: 'Nom',
                                prefixIcon: Icons.person_outline,
                                textCapitalization: TextCapitalization.words,
                                validator: (v) => _obligatoire(v, 'Le nom'),
                                enabled: !_chargement,
                              ),
                              const SizedBox(height: 14),
                              ChampTexte(
                                controller: _telephoneController,
                                label: 'Téléphone',
                                hint: '77 000 00 00',
                                prefixIcon: Icons.phone_outlined,
                                keyboardType: TextInputType.phone,
                                validator: _validerTelephone,
                                enabled: !_chargement,
                              ),
                              const SizedBox(height: 14),
                              ChampTexte(
                                controller: _emailController,
                                label: 'Adresse e-mail',
                                hint: 'exemple@domaine.com',
                                prefixIcon: Icons.mail_outline,
                                keyboardType: TextInputType.emailAddress,
                                validator: _validerEmail,
                                enabled: !_chargement,
                              ),
                              const SizedBox(height: 14),
                              ChampTexte(
                                controller: _permisController,
                                label: 'Numéro de permis (facultatif)',
                                prefixIcon: Icons.drive_eta_outlined,
                                textCapitalization: TextCapitalization.characters,
                                textInputAction: TextInputAction.done,
                                enabled: !_chargement,
                                onFieldSubmitted: (_) => _enregistrer(),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'L\'affectation à un véhicule se gère depuis la liste des '
                        'conducteurs ou le détail d\'un véhicule, avec historique.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _chargement ? null : _enregistrer,
                        child: _chargement
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              )
                            : Text(
                                _estModification
                                    ? 'Enregistrer les modifications'
                                    : 'Ajouter le conducteur',
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
