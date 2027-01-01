import 'package:material_ui/material_ui.dart';

import '../../services/auth_service.dart';
import '../../utils/constantes.dart';
import '../../widgets/champ_texte.dart';
import '../../widgets/message_erreur.dart';

class InscriptionScreen extends StatefulWidget {
  InscriptionScreen({super.key, AuthService? authService})
    : authService = authService ?? AuthService();

  final AuthService authService;

  @override
  State<InscriptionScreen> createState() => _InscriptionScreenState();
}

class _InscriptionScreenState extends State<InscriptionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nomController = TextEditingController();
  final _prenomController = TextEditingController();
  final _adresseController = TextEditingController();
  final _telephoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _motDePasseController = TextEditingController();
  final _confirmationController = TextEditingController();

  String _role = Constantes.roleConducteur;
  bool _chargement = false;
  String? _erreur;

  @override
  void dispose() {
    _nomController.dispose();
    _prenomController.dispose();
    _adresseController.dispose();
    _telephoneController.dispose();
    _emailController.dispose();
    _motDePasseController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  String? _obligatoire(String? valeur, String libelle) {
    if ((valeur ?? '').trim().isEmpty) return '$libelle est obligatoire.';
    return null;
  }

  String? _validerEmail(String? valeur) {
    final email = (valeur ?? '').trim();
    if (email.isEmpty) return 'L\'adresse e-mail est obligatoire.';
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!regex.hasMatch(email)) return 'Adresse e-mail invalide.';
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

  String? _validerMotDePasse(String? valeur) {
    final mdp = valeur ?? '';
    if (mdp.isEmpty) return 'Le mot de passe est obligatoire.';
    if (mdp.length < 6) {
      return 'Le mot de passe doit contenir au moins 6 caractères.';
    }
    return null;
  }

  String? _validerConfirmation(String? valeur) {
    if ((valeur ?? '').isEmpty) return 'Confirmez le mot de passe.';
    if (valeur != _motDePasseController.text) {
      return 'Les mots de passe ne correspondent pas.';
    }
    return null;
  }

  Future<void> _sInscrire() async {
    if (_chargement) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _chargement = true;
      _erreur = null;
    });

    try {
      await widget.authService.inscrire(
        nom: _nomController.text,
        prenom: _prenomController.text,
        adresse: _adresseController.text,
        telephone: _telephoneController.text,
        email: _emailController.text,
        motDePasse: _motDePasseController.text,
        role: _role,
      );
      if (!mounted) return;
      // Retour à l'AuthGate qui affiche désormais l'écran d'accueil.
      Navigator.of(context).pop();
    } catch (erreur) {
      if (!mounted) return;
      setState(() => _erreur = AuthService.traduireErreur(erreur));
    } finally {
      if (mounted) {
        setState(() => _chargement = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Créer un compte')),
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: AutofillGroup(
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
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Informations personnelles',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                ChampTexte(
                                  controller: _prenomController,
                                  label: 'Prénom',
                                  prefixIcon: Icons.badge_outlined,
                                  textCapitalization: TextCapitalization.words,
                                  autofillHints: const [
                                    AutofillHints.givenName,
                                  ],
                                  validator: (v) =>
                                      _obligatoire(v, 'Le prénom'),
                                  enabled: !_chargement,
                                ),
                                const SizedBox(height: 14),
                                ChampTexte(
                                  controller: _nomController,
                                  label: 'Nom',
                                  prefixIcon: Icons.person_outline,
                                  textCapitalization: TextCapitalization.words,
                                  autofillHints: const [
                                    AutofillHints.familyName,
                                  ],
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
                                  autofillHints: const [
                                    AutofillHints.telephoneNumber,
                                  ],
                                  validator: _validerTelephone,
                                  enabled: !_chargement,
                                ),
                                const SizedBox(height: 14),
                                ChampTexte(
                                  controller: _adresseController,
                                  label: 'Adresse',
                                  prefixIcon: Icons.home_outlined,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  autofillHints: const [
                                    AutofillHints.fullStreetAddress,
                                  ],
                                  validator: (v) =>
                                      _obligatoire(v, 'L\'adresse'),
                                  enabled: !_chargement,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Compte et rôle',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                ChampTexte(
                                  controller: _emailController,
                                  label: 'Adresse e-mail',
                                  hint: 'exemple@domaine.com',
                                  prefixIcon: Icons.mail_outline,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [AutofillHints.email],
                                  validator: _validerEmail,
                                  enabled: !_chargement,
                                ),
                                const SizedBox(height: 14),
                                ChampTexte(
                                  controller: _motDePasseController,
                                  label: 'Mot de passe',
                                  estMotDePasse: true,
                                  prefixIcon: Icons.lock_outline,
                                  autofillHints: const [
                                    AutofillHints.newPassword,
                                  ],
                                  validator: _validerMotDePasse,
                                  enabled: !_chargement,
                                ),
                                const SizedBox(height: 14),
                                ChampTexte(
                                  controller: _confirmationController,
                                  label: 'Confirmer le mot de passe',
                                  estMotDePasse: true,
                                  prefixIcon: Icons.lock_reset_outlined,
                                  textInputAction: TextInputAction.done,
                                  validator: _validerConfirmation,
                                  enabled: !_chargement,
                                  onFieldSubmitted: (_) => _sInscrire(),
                                ),
                                const SizedBox(height: 14),
                                DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: _role,
                                  decoration: const InputDecoration(
                                    labelText: 'Rôle',
                                    prefixIcon: Icon(
                                      Icons.manage_accounts_outlined,
                                    ),
                                  ),
                                  items: Constantes.roles
                                      .map(
                                        (role) => DropdownMenuItem(
                                          value: role,
                                          child: Text(
                                            Constantes.libelleRole(role),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: _chargement
                                      ? null
                                      : (valeur) {
                                          if (valeur != null) {
                                            setState(() => _role = valeur);
                                          }
                                        },
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Le rôle choisi ne pourra plus être modifié '
                                  'depuis l\'application.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _chargement ? null : _sInscrire,
                          child: _chargement
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : const Text('Créer mon compte'),
                        ),
                      ],
                    ),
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
