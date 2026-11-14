import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../domain/record.dart';
import '../domain/school_repository.dart';

class FirebaseSchoolRepository implements SchoolRepository {
  FirebaseSchoolRepository(this.db, this.functions);
  final FirebaseFirestore db;
  final FirebaseFunctions functions;
  @override
  Stream<String> get syncStatus => db
      .doc('settings/general')
      .snapshots(includeMetadataChanges: true)
      .map(
        (s) => s.metadata.isFromCache ? 'بيانات مخزنة مؤقتًا' : 'متصل بالسحابة',
      );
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
    Query<Map<String, dynamic>> query = db.collection(collection);
    if (year != null && year.isNotEmpty) {
      query = query.where('academicYearId', isEqualTo: year);
    }
    if (group != null && group.isNotEmpty) {
      query = query.where('groupId', isEqualTo: group);
    }
    if (student != null) query = query.where('studentId', isEqualTo: student);
    final chronological = [
      'activities',
      'notifications',
      'pointTransactions',
      'rewardRedemptions',
      'studentBadges',
    ].contains(collection);
    if (chronological) query = query.orderBy('createdAt', descending: true);
    query = query.orderBy(FieldPath.documentId);
    if (afterId != null) {
      if (chronological) {
        query = query.startAfterDocument(
          await db.collection(collection).doc(afterId).get(),
        );
      } else {
        query = query.startAfter([afterId]);
      }
    }
    final snapshot = await query.limit(limit + 1).get();
    return RecordPage(
      snapshot.docs
          .take(limit)
          .map(
            (d) =>
                SchoolRecord(id: d.id, collection: collection, data: d.data()),
          )
          .toList(),
      snapshot.docs.length > limit,
    );
  }

  @override
  Future<void> save(String collection, String? id, Map<String, dynamic> data) =>
      command('saveRecord', {'collection': collection, 'id': id, 'data': data});
  @override
  Future<void> command(String action, Map<String, dynamic> data) async {
    await functions.httpsCallable(action).call(data);
  }

  @override
  Future<Map<String, dynamic>> report(
    String year,
    String from,
    String to, {
    String? group,
  }) async => Map<String, dynamic>.from(
    (await functions.httpsCallable('generateReport').call({
          'year': year,
          'from': from,
          'to': to,
          'group': group,
        })).data
        as Map,
  );
  @override
  Future<Map<String, dynamic>> backup() async => Map<String, dynamic>.from(
    (await functions.httpsCallable('exportBackup').call()).data as Map,
  );
  @override
  Future<void> restore(Map<String, dynamic> backup) =>
      command('restoreBackup', backup);
  @override
  Future<SchoolRecord?> get(String collection, String id) async {
    final doc = await db.collection(collection).doc(id).get();
    return doc.exists
        ? SchoolRecord(id: doc.id, collection: collection, data: doc.data()!)
        : null;
  }

  @override
  Future<Map<String, dynamic>> query(
    String action,
    Map<String, dynamic> data,
  ) async => Map<String, dynamic>.from(
    (await functions.httpsCallable(action).call(data)).data as Map,
  );
}
