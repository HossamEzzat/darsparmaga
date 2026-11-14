import 'record.dart';

class RecordPage {
  const RecordPage(this.records, this.hasMore);
  final List<SchoolRecord> records;
  final bool hasMore;
}

abstract interface class SchoolRepository {
  Future<RecordPage> list(
    String collection, {
    String? year,
    String? group,
    String? student,
    String? afterId,
    int limit = 50,
  });
  Future<void> save(String collection, String? id, Map<String, dynamic> data);
  Future<void> command(String action, Map<String, dynamic> data);
  Future<Map<String, dynamic>> report(
    String year,
    String from,
    String to, {
    String? group,
  });
  Future<Map<String, dynamic>> backup();
  Future<void> restore(Map<String, dynamic> backup);
  Future<SchoolRecord?> get(String collection, String id);
  Future<Map<String, dynamic>> query(String action, Map<String, dynamic> data);
  Stream<String> get syncStatus;
  bool get preview;
}
