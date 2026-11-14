import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../firebase_options.dart';

import 'package:get_it/get_it.dart';

import '../domain/school_repository.dart';
import '../data/firebase_school_repository.dart';
import '../data/preview_repository.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/auth/data/firebase_auth_repository.dart';
import 'school_session.dart';

const configured = !bool.fromEnvironment('LOCAL_PREVIEW');
Future<void> configureDependencies() async {
  final di = GetIt.I;
  final local = PreviewRepository();
  await local.load();
  if (!configured) {
    di.registerSingleton<AuthRepository>(PreviewAuthRepository());
    di.registerSingleton<SchoolRepository>(local);
    return;
  }
  try {
    await _configureFirebase(di, local);
  } catch (_) {
    if (di.isRegistered<AuthRepository>()) di.unregister<AuthRepository>();
    if (di.isRegistered<SchoolRepository>()) di.unregister<SchoolRepository>();
    if (di.isRegistered<SchoolSession>()) di.unregister<SchoolSession>();
    di.registerSingleton<AuthRepository>(PreviewAuthRepository());
    di.registerSingleton<SchoolRepository>(local);
  }
}

Future<void> _configureFirebase(GetIt di, PreviewRepository local) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;
  final functions = FirebaseFunctions.instanceFor(
    region: const String.fromEnvironment(
      'FUNCTIONS_REGION',
      defaultValue: 'europe-west1',
    ),
  );
  // Disk persistence requires deliberate trusted-device opt-in.
  db.settings = const Settings(
    persistenceEnabled: bool.fromEnvironment('TRUSTED_DEVICE_CACHE'),
  );
  if (const bool.fromEnvironment('USE_EMULATORS')) {
    await auth.useAuthEmulator('127.0.0.1', 9099);
    db.useFirestoreEmulator('127.0.0.1', 8080);
    functions.useFunctionsEmulator('127.0.0.1', 5001);
  }
  final cloud = FirebaseSchoolRepository(db, functions);
  di.registerSingleton<AuthRepository>(
    FirebaseAuthRepository(auth, const String.fromEnvironment('OWNER_UID')),
  );
  di.registerSingleton<SchoolRepository>(cloud);
  di.registerSingleton<SchoolSession>(
    SchoolSession(local: local, cloud: cloud),
  );
}
