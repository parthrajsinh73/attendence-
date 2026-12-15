import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../academics/domain/semester.dart';
import '../../timetable/domain/timetable.dart';
import '../domain/attendance.dart';

typedef SaveIssue = ({String uid, String message});

class AttendanceRepository {
  AttendanceRepository(this._db, this._auth);
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final _issues = StreamController<SaveIssue>.broadcast();
  Stream<SaveIssue> get issues => _issues.stream;
  void dispose() => _issues.close();

  Stream<SnapshotBatch<T>> _watch<T>(
    String collection,
    String cycleId,
    String? uid,
    T Function(QueryDocumentSnapshot<Map<String, dynamic>>) decode,
  ) {
    final query = _db
        .collection(collection)
        .where('cycleId', isEqualTo: cycleId);
    return (uid == null ? query : query.where('userId', isEqualTo: uid))
        .snapshots(includeMetadataChanges: true)
        .map(
          (result) => SnapshotBatch(
            result.docs.map(decode).toList(),
            pending: result.metadata.hasPendingWrites,
            cached: result.metadata.isFromCache,
          ),
        );
  }

  Stream<SnapshotBatch<AttendanceRecord>> records(AttendanceKey key) =>
      _records(key.cycleId, key.uid);
  Stream<SnapshotBatch<AttendanceRecord>> adminRecords(String cycleId) =>
      _records(cycleId, null);
  Stream<SnapshotBatch<AttendanceRecord>> _records(
    String cycleId,
    String? uid,
  ) => _watch(
    'attendanceRecords',
    cycleId,
    uid,
    (doc) => AttendanceRecord.fromMap(doc.data()),
  );

  Stream<SnapshotBatch<Adjustment>> adjustments(AttendanceKey key) =>
      _adjustments(key.cycleId, key.uid);
  Stream<SnapshotBatch<Adjustment>> adminAdjustments(String cycleId) =>
      _adjustments(cycleId, null);
  Stream<SnapshotBatch<Adjustment>> _adjustments(String cycleId, String? uid) =>
      _watch('attendanceAdjustments', cycleId, uid, (doc) {
        final data = doc.data();
        final committed = data['createdAt'] as Timestamp?;
        final local = data['clientAt'] as Timestamp;
        return Adjustment(
          id: doc.id,
          userId: data['userId'] as String,
          cycleId: data['cycleId'] as String,
          subjectId: data['subjectId'] as String,
          attended: data['attended'] as int,
          total: data['total'] as int,
          at: (committed ?? local).toDate().toUtc(),
          pending: doc.metadata.hasPendingWrites,
        );
      });

  void _authorize(String uid, Semester semester) {
    if (_auth.currentUser?.uid != uid) {
      throw StateError('Please sign in again.');
    }
    if (semester.phase(campusToday()) != Phase.active) {
      throw StateError('Only the active semester can be edited.');
    }
  }

  // Firestore emits a local snapshot immediately but the write Future only
  // completes after server acknowledgement. Never block the UI on that Future.
  void _enqueue(String uid, String label, Future<void> write) {
    unawaited(
      write.catchError((Object error) {
        if (_issues.isClosed || _auth.currentUser?.uid != uid) return;
        final denied =
            error is FirebaseException && error.code == 'permission-denied';
        _issues.add((
          uid: uid,
          message: denied
              ? '$label could not sync. Check the semester, class and account access.'
              : 'Could not save $label. Review the current value and try again.',
        ));
      }),
    );
  }

  void mark(String uid, Semester semester, Lecture lecture, Mark? status) {
    _authorize(uid, semester);
    if (lecture.cancelled ||
        lecture.slot.cycleId != semester.id ||
        lecture.day.isAfter(campusToday()) ||
        lecture.day.isBefore(semester.start)) {
      throw StateError('This session cannot be marked.');
    }
    final doc = _db
        .collection('attendanceRecords')
        .doc('${uid}_${lecture.occurrenceId}');
    final write = status == null
        ? doc.delete()
        : doc.set({
            'userId': uid,
            'cycleId': semester.id,
            'subjectId': lecture.slot.subjectId,
            'slotId': lecture.slot.id,
            'date': dayKey(lecture.day),
            'status': status.name,
            'updatedAt': FieldValue.serverTimestamp(),
          });
    _enqueue(uid, '${lecture.subject.code} on ${dayKey(lecture.day)}', write);
  }

  void adjust(
    String uid,
    Semester semester,
    Subject subject,
    int total,
    int attended,
  ) {
    _authorize(uid, semester);
    if (subject.cycleId != semester.id ||
        subject.id == null ||
        total < 0 ||
        total > 999999999 ||
        attended < 0 ||
        attended > total) {
      throw StateError('Use valid lecture counts for this subject.');
    }
    final write = _db.collection('attendanceAdjustments').doc().set({
      'userId': uid,
      'cycleId': semester.id,
      'subjectId': subject.id,
      'attended': attended,
      'total': total,
      'createdAt': FieldValue.serverTimestamp(),
      'clientAt': Timestamp.now(),
    });
    _enqueue(uid, '${subject.code} base counts', write);
  }
}
