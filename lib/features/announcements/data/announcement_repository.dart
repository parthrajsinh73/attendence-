import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_app_installations/firebase_app_installations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class AnnouncementRepository {
  AnnouncementRepository(this._db, this._functions, this._messaging);
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final FirebaseMessaging _messaging;

  Stream<bool> preference(String uid) => _db
      .doc('notificationSettings/$uid')
      .snapshots()
      .map((doc) => doc.data()?['announcements'] == true)
      .distinct();
  Stream<String> get refreshes => _messaging.onRegistered;

  Future<void> _update(String uid, String action, [String? fid]) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) return;
    await _functions.httpsCallable('updateAnnouncements').call({
      'action': action,
      'fid': ?fid,
    });
  }

  Future<void> change(String uid, bool enabled) async {
    if (!enabled) return _update(uid, 'disable');
    final permission = await _messaging.requestPermission();
    if (permission.authorizationStatus != AuthorizationStatus.authorized) {
      throw StateError('Allow notifications for Daymark in Android settings.');
    }
    await _messaging.register();
    final fid = await FirebaseInstallations.instance.getId();
    await _update(uid, 'enable', fid);
  }

  Future<void> sync(String uid, [String? refreshed]) async {
    final permission = await _messaging.getNotificationSettings();
    if (permission.authorizationStatus != AuthorizationStatus.authorized) {
      return;
    }
    if (refreshed == null) {
      final setting = await _db.doc('notificationSettings/$uid').get();
      if (setting.data()?['announcements'] != true) {
        await _update(
          uid,
          'sync',
          await FirebaseInstallations.instance.getId(),
        );
        return;
      }
      await _messaging.register();
    }
    await _update(
      uid,
      'sync',
      refreshed ?? await FirebaseInstallations.instance.getId(),
    );
  }

  // Best effort when offline. The next signed-in session reclaims its own fid.
  Future<void> detach(String uid) async {
    try {
      final fid = await FirebaseInstallations.instance.getId().timeout(
        const Duration(seconds: 2),
      );
      await _update(uid, 'detach', fid).timeout(const Duration(seconds: 3));
    } on Exception {
      // A signed-out device must not hold up local sign-out on a lost connection.
    }
    try {
      await _messaging.unregister().timeout(const Duration(seconds: 2));
    } on Exception {
      // Registration is reconciled when a new session connects.
    }
  }
}
