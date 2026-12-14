import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../academics/presentation/catalog_providers.dart';
import '../data/timetable_repository.dart';
import '../domain/timetable.dart';

final timetableRepositoryProvider = Provider(
  (ref) => TimetableRepository(
    FirebaseFirestore.instance,
    FirebaseFunctions.instanceFor(region: 'us-central1'),
  ),
);

final _slots = StreamProvider.autoDispose.family<List<WeeklySlot>, String>(
  (ref, id) => ref.watch(timetableRepositoryProvider).slots(id),
);
final _changes = StreamProvider.autoDispose.family<List<DateChange>, String>(
  (ref, id) => ref.watch(timetableRepositoryProvider).changes(id),
);

final timetableProvider = Provider.autoDispose
    .family<AsyncValue<Timetable>, String>((ref, id) {
      final subjects = ref.watch(subjectsProvider(id));
      final slots = ref.watch(_slots(id));
      final changes = ref.watch(_changes(id));
      for (final stream in <AsyncValue<Object>>[subjects, slots, changes]) {
        if (stream.hasError) {
          return AsyncError(stream.error!, stream.stackTrace!);
        }
      }
      if (!subjects.hasValue || !slots.hasValue || !changes.hasValue) {
        return const AsyncLoading();
      }
      return AsyncData(
        Timetable(
          subjects.requireValue,
          slots.requireValue,
          changes.requireValue,
        ),
      );
    });

void retryTimetable(WidgetRef ref, String id) {
  ref.invalidate(subjectsProvider(id));
  ref.invalidate(_slots(id));
  ref.invalidate(_changes(id));
}
