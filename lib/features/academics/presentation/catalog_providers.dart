import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/catalog_repository.dart';
import '../domain/semester.dart';

final catalogProvider = Provider(
  (ref) => CatalogRepository(
    FirebaseFirestore.instance,
    FirebaseFunctions.instanceFor(region: 'us-central1'),
  ),
);
final semestersProvider = StreamProvider.autoDispose<List<Semester>>(
  (ref) => ref.watch(catalogProvider).semesters(),
);
final subjectsProvider = StreamProvider.autoDispose
    .family<List<Subject>, String>(
      (ref, id) => ref.watch(catalogProvider).subjects(id),
    );
final todayProvider = StreamProvider.autoDispose<DateTime>((ref) async* {
  yield campusToday();
  yield* Stream.periodic(
    const Duration(seconds: 30),
    (_) => campusToday(),
  ).distinct();
});
