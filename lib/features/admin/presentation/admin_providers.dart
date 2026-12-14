import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';

final adminProvider = Provider(
  (ref) => AdminRepository(
    FirebaseFunctions.instanceFor(region: 'us-central1'),
    ref.watch(authRepositoryProvider),
  ),
);
final overviewProvider = FutureProvider.autoDispose<AdminOverview>(
  (ref) => ref.watch(adminProvider).overview(),
  retry: (_, _) => null,
);
final directoryProvider = FutureProvider.autoDispose
    .family<DirectoryPage, Search>(
      (ref, search) => ref.watch(adminProvider).search(search),
      retry: (_, _) => null,
    );
