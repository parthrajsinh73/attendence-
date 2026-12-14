import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../academics/domain/semester.dart';
import '../../academics/presentation/catalog_providers.dart';
import '../../timetable/presentation/timetable_providers.dart';
import '../data/attendance_repository.dart';
import '../domain/attendance.dart';

final attendanceRepositoryProvider = Provider((ref) {
  final repository = AttendanceRepository(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final saveIssuesProvider = StreamProvider.autoDispose<SaveIssue>(
  (ref) => ref.watch(attendanceRepositoryProvider).issues,
);

final _records = StreamProvider.autoDispose
    .family<SnapshotBatch<AttendanceRecord>, AttendanceKey>(
      (ref, key) => ref.watch(attendanceRepositoryProvider).records(key),
    );
final _edits = StreamProvider.autoDispose
    .family<SnapshotBatch<Adjustment>, AttendanceKey>(
      (ref, key) => ref.watch(attendanceRepositoryProvider).adjustments(key),
    );

typedef BookRequest = ({String uid, Semester cycle});
AttendanceKey _key(BookRequest request) =>
    (uid: request.uid, cycleId: request.cycle.id);

final attendanceProvider = Provider.autoDispose
    .family<AsyncValue<AttendanceBook>, BookRequest>((ref, request) {
      final key = _key(request);
      final timetable = ref.watch(timetableProvider(key.cycleId));
      final records = ref.watch(_records(key));
      final adjustments = ref.watch(_edits(key));
      final today = ref.watch(todayProvider).value ?? campusToday();
      for (final source in <AsyncValue<Object>>[
        timetable,
        records,
        adjustments,
      ]) {
        if (source.hasError) {
          return AsyncError(source.error!, source.stackTrace!);
        }
      }
      if (!timetable.hasValue || !records.hasValue || !adjustments.hasValue) {
        return const AsyncLoading();
      }
      return AsyncData(
        AttendanceBook(
          request.cycle,
          timetable.requireValue,
          today,
          records.requireValue,
          adjustments.requireValue,
        ),
      );
    });

void retryAttendance(WidgetRef ref, BookRequest request) {
  final key = _key(request);
  retryTimetable(ref, key.cycleId);
  ref.invalidate(_records(key));
  ref.invalidate(_edits(key));
}
