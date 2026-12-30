import 'package:firebase_core/firebase_core.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_options.dart';
import 'screens/auth/auth_gate.dart';
import 'utils/constantes.dart';
import 'utils/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await initializeDateFormatting('fr_FR', null);
  runApp(const ApplicationFlotte());
}

class ApplicationFlotte extends StatelessWidget {
  const ApplicationFlotte({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Constantes.appNom,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.clair,
      home: const AuthGate(),
    );
  }
}
