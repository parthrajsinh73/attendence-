import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../../core/backend.dart';
import 'spark_schedule_writer.dart';
import '../domain/semester.dart';

class CatalogRepository {
  CatalogRepository(this._db, this._functions);
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  Stream<List<Semester>> semesters() => _db
      .collection('cycles')
      .orderBy('startDate', descending: true)
      .snapshots()
      .map(
        (batch) => [
          for (final d in batch.docs) Semester.fromMap(d.id, d.data()),
        ],
      );

  Stream<List<Subject>> subjects(String cycleId) => _db
      .collection('subjects')
      .where('cycleId', isEqualTo: cycleId)
      .snapshots()
      .map(
        (batch) =>
            [for (final d in batch.docs) Subject.fromMap(d.id, d.data())]
              ..sort((a, b) => a.code.compareTo(b.code)),
      );

  Future<void> _mutate(String action, Map<String, dynamic> data) async {
    if (!useCloudFunctions) return SparkScheduleWriter(_db).write(action, data);
    await _functions.httpsCallable('manageCatalog').call({
      'action': action,
      ...data,
    });
  }

  Future<void> saveSemester(
    String? id,
    String name,
    DateTime start,
    DateTime end,
  ) => _mutate('saveCycle', {
    'id': id,
    'name': name.trim(),
    'startDate': dayKey(start),
    'endDate': dayKey(end),
  });
  Future<void> deleteSemester(String id) => _mutate('deleteCycle', {'id': id});
  Future<void> saveSubject(Subject subject) =>
      _mutate('saveSubject', subject.toMap());
  Future<void> deleteSubject(Subject subject) =>
      _mutate('deleteSubject', {'id': subject.id, 'cycleId': subject.cycleId});
}
