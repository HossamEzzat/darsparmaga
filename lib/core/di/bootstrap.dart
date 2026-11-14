import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get_it/get_it.dart';

import '../../firebase_options.dart';
import '../../features/auth/data/firebase_auth_repository.dart';
import '../../features/auth/data/local_auth_repository.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../data/firestore_engine_repository.dart';
import '../data/preview_repository.dart';
import '../domain/school_repository.dart';

const localPreview = bool.fromEnvironment('LOCAL_PREVIEW');

Future<void> configureDependencies() async {
  final di = GetIt.I;
  if (localPreview) {
    final local = PreviewRepository();
    await local.load();
    local.engine.prepareCohort();
    di.registerSingleton<AuthRepository>(LocalAuthRepository());
    di.registerSingleton<SchoolRepository>(local);
    return;
  }

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;
  db.settings = const Settings(
    persistenceEnabled: bool.fromEnvironment('TRUSTED_DEVICE_CACHE'),
  );
  final cloud = FirestoreEngineRepository(db);
  di.registerSingleton<AuthRepository>(
    FirebaseAuthRepository(
      auth,
      const String.fromEnvironment('OWNER_UID'),
    ),
  );
  di.registerSingleton<SchoolRepository>(cloud);
  if (auth.currentUser != null) {
    await cloud.hydrate();
  }
}
