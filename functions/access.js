'use strict';

const {getAuth} = require('firebase-admin/auth');
const {getFirestore, FieldValue} = require('firebase-admin/firestore');
const {onCall, HttpsError} = require('firebase-functions/v2/https');

const db = getFirestore();
const auth = getAuth();
const stamp = () => FieldValue.serverTimestamp();

function requireThat(ok, message, code = 'invalid-argument') {
  if (!ok) throw new HttpsError(code, message);
}
function str(raw, limit, name, required = true) {
  requireThat(typeof raw === 'string', 'Invalid ' + name + '.');
  const value = raw.trim();
  requireThat((!required || value) && value.length <= limit, 'Check ' + name + '.');
  return value;
}
function id(value) {
  requireThat(typeof value === 'string' && /^[^/]{1,128}$/.test(value) &&
    !['.', '..'].includes(value), 'Invalid document ID.');
  return value;
}

async function authorize(request, adminOnly) {
  const caller = request.auth;
  requireThat(caller, 'Sign in again.', 'unauthenticated');
  const {uid, token} = caller;
  const role = token.role;
  const message = 'Your account cannot perform this action.';
  requireThat(role === 'admin' || (!adminOnly && role === 'student'), message, 'permission-denied');
  const [record, profile] = await Promise.all([
    auth.getUser(uid), db.doc('users/' + id(uid)).get(),
  ]);
  requireThat(!record.disabled && record.customClaims?.role === role &&
    profile.get('role') === role && profile.get('disabled') === false && !(profile.get('lockUntil') > Date.now()),
    message, 'permission-denied');
  return uid;
}

function callable(action, adminOnly = true) {
  return onCall({region: 'us-central1', timeoutSeconds: 180}, async (request) => {
    try {
      const uid = await authorize(request, adminOnly);
      return await action(request.data || {}, uid);
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      const errors = {
        'auth/email-already-exists': ['already-exists', 'This email already has an account.'],
        'auth/invalid-email': ['invalid-argument', 'Enter a valid email address.'],
        'auth/user-not-found': ['not-found', 'The account no longer exists. Refresh the list.'],
        'auth/invalid-page-token': ['invalid-argument', 'Please restart your search.'],
      };
      if (errors[error.code]) throw new HttpsError(...errors[error.code]);
      console.error('Admin operation failed', error.code || error.name);
      throw new HttpsError('internal', 'Could not finish the request. Refresh and check the current state.');
    }
  });
}
module.exports = {db, auth, stamp, requireThat, str, id, callable};
