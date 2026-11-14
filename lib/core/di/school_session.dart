import 'package:get_it/get_it.dart';

import '../data/preview_repository.dart';
import '../domain/school_repository.dart';

/// Chooses the on-device record or the Firebase record after sign-in.
class SchoolSession {
  SchoolSession({required this.local, required this.cloud});
  final PreviewRepository local;
  final SchoolRepository cloud;

  void useLocal() => _bind(local);
  void useCloud() => _bind(cloud);

  void _bind(SchoolRepository repository) {
    final registry = GetIt.I;
    if (registry.isRegistered<SchoolRepository>()) {
      registry.unregister<SchoolRepository>();
    }
    registry.registerSingleton<SchoolRepository>(repository);
  }
}
