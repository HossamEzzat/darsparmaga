import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/record.dart';
import '../domain/school_engine.dart';
import '../domain/school_repository.dart';

/// School records stored on this device. Nothing is uploaded.
class PreviewRepository implements SchoolRepository {
  PreviewRepository({SchoolEngine? engine}) : engine = engine ?? SchoolEngine();
  final SchoolEngine engine;
  SharedPreferences? _preferences;
  String? _storageError;
  bool _loadAttempted = false;
  static const storageKey = 'genuis.local.v1';

  Future<void> load() async {
    _loadAttempted = true;
    try {
      _preferences = await SharedPreferences.getInstance();
      final raw = _preferences!.getString(storageKey);
      if (raw != null && raw.isNotEmpty) {
        engine.loadState(Map<String, dynamic>.from(jsonDecode(raw) as Map));
      }
    } catch (_) {
      _storageError = 'تعذر قراءة السجل المحلي. لم تُستبدل البيانات المحفوظة. استخدم نسختك الاحتياطية أو تحقّق من إعدادات التخزين.';
      _preferences = null;
    }
  }

  Future<void> _persist() async {
    final preferences = _preferences;
    if (preferences == null) {
      if (_loadAttempted) {
        throw StateError(_storageError ?? 'التخزين المحلي غير متاح.');
      }
      return;
    }
    final saved = await preferences.setString(
      storageKey,
      jsonEncode(engine.exportBackup()),
    );
    if (!saved) {
      throw StateError('تعذر حفظ البيانات على الجهاز. لم يتم اعتماد التعديل.');
    }
  }

  Future<void> _tail = Future.value();
  Future<void> _commit(void Function() mutation) {
    final operation = _tail.then((_) async {
      if (_storageError != null) throw StateError(_storageError!);
      final before = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(engine.exportBackup())) as Map,
      );
      try {
        mutation();
        await _persist();
      } catch (_) {
        engine.loadState(before);
        rethrow;
      }
    });
    _tail = operation.then(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return operation;
  }

  SchoolRecord _record(String collection, Map<String, dynamic> row) {
    final data = Map<String, dynamic>.from(row)..remove('id');
    return SchoolRecord(
      id: row['id'] as String,
      collection: collection,
      data: data,
    );
  }

  @override
  Stream<String> get syncStatus => Stream.value('سجل محفوظ على هذا الجهاز');
  @override
  bool get preview => true;

  @override
  Future<RecordPage> list(
    String collection, {
    String? year,
    String? group,
    String? student,
    String? afterId,
    int limit = 50,
  }) async {
    final page = engine.list(
      collection,
      year: year,
      group: group,
      student: student,
      afterId: afterId,
      limit: limit,
    );
    return RecordPage(
      page.rows.map((row) => _record(collection, row)).toList(),
      page.hasMore,
    );
  }

  @override
  Future<void> save(
    String collection,
    String? id,
    Map<String, dynamic> data,
  ) async {
    await _commit(() {
      engine.saveRecord(
        collection,
        id,
        engine.cohortDefaults(collection, data),
      );
      if (collection == 'students' &&
          engine.read('settings', 'general')?['simpleCohort'] == true) {
        engine.prepareCohort();
      }
    });
  }

  @override
  Future<void> command(String action, Map<String, dynamic> data) async {
    await _commit(() {
      engine.dispatch(action, data);
      if (action == 'importStudents' &&
          engine.read('settings', 'general')?['simpleCohort'] == true) {
        engine.prepareCohort();
      }
    });
  }

  @override
  Future<Map<String, dynamic>> report(
    String year,
    String from,
    String to, {
    String? group,
  }) async => engine.report(year, from, to, group: group);

  @override
  Future<Map<String, dynamic>> backup() async => engine.exportBackup();

  @override
  Future<void> restore(Map<String, dynamic> backup) async {
    await _commit(() => engine.dispatch('restoreBackup', backup));
  }

  @override
  Future<SchoolRecord?> get(String collection, String id) async {
    final data = engine.read(collection, id);
    if (data == null) return null;
    return SchoolRecord(id: id, collection: collection, data: data);
  }

  @override
  Future<Map<String, dynamic>> query(
    String action,
    Map<String, dynamic> data,
  ) async => engine.query(action, data);
}
