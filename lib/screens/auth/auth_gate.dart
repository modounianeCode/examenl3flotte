import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/utilisateur.dart';
import '../../services/auth_service.dart';
import '../../widgets/indicateur_chargement.dart';
import '../../widgets/message_erreur.dart';
import '../accueil/accueil_screen.dart';
import 'login_screen.dart';

/// Écran racine : protège les écrans privés et restaure la session.
/// Si aucun utilisateur n'est connecté, affiche la page de connexion.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  static final AuthService _authService = AuthService();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authService.changementsAuth,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: IndicateurChargement(message: 'Vérification de la session...'),
          );
        }

        final user = snapshot.data;
        if (user == null) {
          return LoginScreen(authService: _authService);
        }

        return _ChargementProfil(
          key: ValueKey(user.uid),
          authService: _authService,
        );
      },
    );
  }
}

class _ChargementProfil extends StatefulWidget {
  const _ChargementProfil({super.key, required this.authService});

  final AuthService authService;

  @override
  State<_ChargementProfil> createState() => _ChargementProfilState();
}

class _ChargementProfilState extends State<_ChargementProfil> {
  late Future<Utilisateur?> _futurProfil;

  @override
  void initState() {
    super.initState();
    _futurProfil = widget.authService.utilisateurCourant();
  }

  void _reessayer() {
    setState(() {
      _futurProfil = widget.authService.utilisateurCourant();
    });
  }

  Future<void> _seDeconnecter() async {
    try {
      await widget.authService.deconnecter();
    } catch (_) {
      // La déconnexion locale sera retentée via l'écran d'erreur.
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Utilisateur?>(
      future: _futurProfil,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: IndicateurChargement(message: 'Chargement du profil...'),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MessageErreur(
                        message: AuthService.traduireErreur(snapshot.error!),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _reessayer,
                        child: const Text('Réessayer'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _seDeconnecter,
                        child: const Text('Se déconnecter'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final utilisateur = snapshot.data;
        if (utilisateur == null) {
          return LoginScreen(authService: widget.authService);
        }

        return AccueilScreen(
          utilisateur: utilisateur,
          authService: widget.authService,
        );
      },
    );
  }
}
