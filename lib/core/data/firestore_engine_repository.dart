import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/record.dart';
import '../domain/school_engine.dart';
import '../domain/school_repository.dart';

/// Shared cloud school record: one Auth account, Firestore as source of truth.
class FirestoreEngineRepository implements SchoolRepository {
  FirestoreEngineRepository(this.db, {SchoolEngine? engine})
    : engine = engine ?? SchoolEngine();

  final FirebaseFirestore db;
  final SchoolEngine engine;
  bool _ready = false;
  Future<void> _tail = Future.value();

  Future<void> hydrate() async {
    final data = <String, List<Map<String, dynamic>>>{};
    for (final name in SchoolEngine.backupCollections) {
      try {
        final snapshot = await db.collection(name).get();
        if (snapshot.docs.isEmpty) continue;
        data[name] = [
          for (final doc in snapshot.docs) {'id': doc.id, ...doc.data()},
        ];
      } on FirebaseException catch (e) {
        // Skip collections blocked by older rules so the app can still open.
        if (e.code == 'permission-denied') continue;
        rethrow;
      }
    }
    engine.loadState({'version': 1, 'data': data});
    _ready = true;
    final before = _index(engine.exportBackup());
    engine.dispatch('purgeLegacyCohort', {});
    engine.prepareCohort();
    await _writeDiff(before, _index(engine.exportBackup()));
  }

  void _ensureReady() {
    if (!_ready) {
      throw StateError('لم تُحمَّل بيانات السحابة بعد. أعد تسجيل الدخول.');
    }
  }

  Map<String, Map<String, Map<String, dynamic>>> _index(
    Map<String, dynamic> backup,
  ) {
    final data = backup['data'];
    final indexed = <String, Map<String, Map<String, dynamic>>>{};
    if (data is! Map) return indexed;
    for (final entry in data.entries) {
      if (entry.value is! List) continue;
      final rows = <String, Map<String, dynamic>>{};
      for (final row in entry.value as List) {
        if (row is! Map || row['id'] is! String) continue;
        final copy = Map<String, dynamic>.from(row);
        final id = copy.remove('id') as String;
        rows[id] = copy;
      }
      indexed['${entry.key}'] = rows;
    }
    return indexed;
  }

  Future<void> _writeDiff(
    Map<String, Map<String, Map<String, dynamic>>> before,
    Map<String, Map<String, Map<String, dynamic>>> after,
  ) async {
    final ops = <void Function(WriteBatch)>[];
    final collections = {...before.keys, ...after.keys};
    for (final collection in collections) {
      final previous = before[collection] ?? const {};
      final next = after[collection] ?? const {};
      for (final id in {...previous.keys, ...next.keys}) {
        final oldRow = previous[id];
        final newRow = next[id];
        if (newRow == null) {
          ops.add((batch) => batch.delete(db.collection(collection).doc(id)));
        } else if (oldRow == null || jsonEncode(oldRow) != jsonEncode(newRow)) {
          final payload = Map<String, dynamic>.from(newRow);
          ops.add(
            (batch) => batch.set(db.collection(collection).doc(id), payload),
          );
        }
      }
    }
    const chunk = 400;
    for (var i = 0; i < ops.length; i += chunk) {
      final batch = db.batch();
      for (final op in ops.skip(i).take(chunk)) {
        op(batch);
      }
      await batch.commit();
    }
  }

  Future<void> _commit(void Function() mutation) {
    final operation = _tail.then((_) async {
      _ensureReady();
      final before = _index(
        Map<String, dynamic>.from(
          jsonDecode(jsonEncode(engine.exportBackup())) as Map,
        ),
      );
      try {
        mutation();
        final after = _index(engine.exportBackup());
        await _writeDiff(before, after);
      } catch (_) {
        engine.loadState({
          'version': 1,
          'data': {
            for (final entry in before.entries)
              entry.key: [
                for (final row in entry.value.entries)
                  {'id': row.key, ...row.value},
              ],
          },
        });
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
  Stream<String> get syncStatus => Stream.value('متصل بالسجل المشترك');

  @override
  bool get preview => false;

  @override
  Future<RecordPage> list(
    String collection, {
    String? year,
    String? group,
    String? student,
    String? afterId,
    int limit = 50,
  }) async {
    _ensureReady();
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
  }) async {
    _ensureReady();
    return engine.report(year, from, to, group: group);
  }

  @override
  Future<Map<String, dynamic>> backup() async {
    _ensureReady();
    return engine.exportBackup();
  }

  @override
  Future<void> restore(Map<String, dynamic> backup) async {
    await _commit(() => engine.dispatch('restoreBackup', backup));
  }

  @override
  Future<SchoolRecord?> get(String collection, String id) async {
    _ensureReady();
    final data = engine.read(collection, id);
    if (data == null) return null;
    return SchoolRecord(id: id, collection: collection, data: data);
  }

  @override
  Future<Map<String, dynamic>> query(
    String action,
    Map<String, dynamic> data,
  ) async {
    _ensureReady();
    return engine.query(action, data);
  }
}
