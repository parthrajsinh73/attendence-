import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/announcement_repository.dart';

final announcementsProvider = Provider(
  (ref) => AnnouncementRepository(
    FirebaseFirestore.instance,
    FirebaseFunctions.instanceFor(region: 'us-central1'),
    FirebaseMessaging.instance,
  ),
);
final announcementPreference = StreamProvider.autoDispose.family<bool, String>(
  (ref, uid) => ref.watch(announcementsProvider).preference(uid),
);
