import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../announcements/presentation/announcement_providers.dart';
import '../data/firebase_auth_repository.dart';
import '../domain/session.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return FirebaseAuthRepository(
    FirebaseAuth.instance,
    FirebaseFirestore.instance,
    FirebaseFunctions.instanceFor(region: 'us-central1'),
    ref.watch(announcementsProvider).detach,
  );
});

final _identity = StreamProvider<String?>((ref) {
  return ref.watch(authRepositoryProvider).identities;
});

final _access = StreamProvider.autoDispose.family<Session, String>((ref, uid) {
  return ref.watch(authRepositoryProvider).watchSession(uid);
}, retry: (attempt, error) => null);

final sessionProvider = Provider<AsyncValue<Session?>>((ref) {
  final identity = ref.watch(_identity);
  if (identity.hasError) {
    return AsyncError(identity.error!, identity.stackTrace!);
  }
  if (identity.isLoading) return const AsyncLoading();
  final uid = identity.value;
  if (uid == null) return const AsyncData(null);
  final access = ref.watch(_access(uid));
  if (access.hasError) return AsyncError(access.error!, access.stackTrace!);
  if (access.isLoading) return const AsyncLoading();
  return AsyncData(access.requireValue);
});

void retryAccess(WidgetRef ref) {
  final uid = ref.read(_identity).value;
  if (uid == null) {
    ref.invalidate(_identity);
  } else {
    ref.invalidate(_access(uid));
  }
}
