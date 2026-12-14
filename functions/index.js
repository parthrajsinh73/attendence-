'use strict';

const {initializeApp} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore, FieldValue} = require('firebase-admin/firestore');
const {onCall, HttpsError} = require('firebase-functions/v2/https');

initializeApp();

// No client-supplied uid, profile fields or role is trusted here.
exports.ensureProfile = onCall({region: 'us-central1'}, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in first.');
  const uid = request.auth.uid;
  const auth = getAuth();
  const db = getFirestore();
  const profile = db.doc('users/' + uid);
  const user = await auth.getUser(uid);
  if (user.disabled || !user.email) {
    throw new HttpsError('permission-denied', 'This account is unavailable.');
  }
  const role = user.customClaims?.role ?? 'student';
  if (!['admin', 'student'].includes(role)) {
    throw new HttpsError('failed-precondition', 'Unknown role.');
  }
  const existing = await profile.get();
  if (existing.exists && (existing.get('disabled') || existing.get('role') !== role)) {
    throw new HttpsError('permission-denied', 'Account access needs review.');
  }
  if (!user.customClaims?.role) {
    await auth.setCustomUserClaims(uid, {...user.customClaims, role: 'student'});
  }
  await db.runTransaction(async (tx) => {
    const snapshot = await tx.get(profile);
    if (snapshot.exists) {
      if (snapshot.get('disabled') || snapshot.get('role') !== role) {
        throw new HttpsError('permission-denied', 'Account access changed.');
      }
      return;
    }
    tx.create(profile, {
      email: user.email, displayName: user.displayName || '',
      role, disabled: false, createdAt: FieldValue.serverTimestamp(),
    });
  });
  return {role};
});

const people = require('./people');
const announcements = require('./announcements');
exports.manageUsers = people.manageUsers;
exports.adminOverview = people.adminOverview;
exports.manageCatalog = require('./catalog').manageCatalog;
exports.updateAnnouncements = announcements.updateAnnouncements;
exports.broadcast = announcements.broadcast;
exports.manageTimetable = require('./timetable').manageTimetable;
