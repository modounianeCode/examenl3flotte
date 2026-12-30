import 'package:material_ui/material_ui.dart';

import '../../services/auth_service.dart';
import '../../utils/constantes.dart';
import '../../widgets/champ_texte.dart';
import '../../widgets/message_erreur.dart';
import 'inscription_screen.dart';

class LoginScreen extends StatefulWidget {
  LoginScreen({super.key, AuthService? authService})
      : authService = authService ?? AuthService();

  final AuthService authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _motDePasseController = TextEditingController();

  bool _chargement = false;
  String? _erreur;

  @override
  void dispose() {
    _emailController.dispose();
    _motDePasseController.dispose();
    super.dispose();
  }

  String? _validerEmail(String? valeur) {
    final email = (valeur ?? '').trim();
    if (email.isEmpty) return 'L\'adresse e-mail est obligatoire.';
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!regex.hasMatch(email)) return 'Adresse e-mail invalide.';
    return null;
  }

  String? _validerMotDePasse(String? valeur) {
    if ((valeur ?? '').isEmpty) return 'Le mot de passe est obligatoire.';
    return null;
  }

  Future<void> _seConnecter() async {
    if (_chargement) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _chargement = true;
      _erreur = null;
    });

    try {
      await widget.authService.connecter(
        _emailController.text,
        _motDePasseController.text,
      );
      // AuthGate écoute authStateChanges et bascule vers l'écran d'accueil.
    } catch (erreur) {
      if (!mounted) return;
      setState(() => _erreur = AuthService.traduireErreur(erreur));
    } finally {
      if (mounted) {
        setState(() => _chargement = false);
      }
    }
  }

  void _ouvrirInscription() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InscriptionScreen(authService: widget.authService),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: AutofillGroup(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.local_gas_station_rounded,
                            size: 40,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          Constantes.appNom,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Gestion de la flotte et des bons de carburant',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 28),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Connexion',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (_erreur != null) ...[
                                  MessageErreur(message: _erreur),
                                  const SizedBox(height: 16),
                                ],
                                ChampTexte(
                                  controller: _emailController,
                                  label: 'Adresse e-mail',
                                  hint: 'exemple@domaine.com',
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.email],
                                  prefixIcon: Icons.mail_outline,
                                  validator: _validerEmail,
                                  enabled: !_chargement,
                                ),
                                const SizedBox(height: 16),
                                ChampTexte(
                                  controller: _motDePasseController,
                                  label: 'Mot de passe',
                                  estMotDePasse: true,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.password],
                                  prefixIcon: Icons.lock_outline,
                                  validator: _validerMotDePasse,
                                  enabled: !_chargement,
                                  onFieldSubmitted: (_) => _seConnecter(),
                                ),
                                const SizedBox(height: 20),
                                FilledButton(
                                  onPressed: _chargement ? null : _seConnecter,
                                  child: _chargement
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                      : const Text('Se connecter'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: _chargement ? null : _ouvrirInscription,
                          child: const Text(
                            'Pas encore de compte ? S\'inscrire',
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
      ),
    );
  }
}
