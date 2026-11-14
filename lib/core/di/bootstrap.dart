import 'package:get_it/get_it.dart';

import '../domain/school_repository.dart';
import '../data/preview_repository.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/auth/data/local_auth_repository.dart';

Future<void> configureDependencies() async {
  final di = GetIt.I;
  final local = PreviewRepository();
  await local.load();
  di.registerSingleton<AuthRepository>(LocalAuthRepository());
  di.registerSingleton<SchoolRepository>(local);
}
