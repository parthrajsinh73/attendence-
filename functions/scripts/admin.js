'use strict';

const {initializeApp, applicationDefault} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore, FieldValue} = require('firebase-admin/firestore');

async function promote() {
  const [projectId, uid, email] = process.argv.slice(2);
  if (!projectId || !uid || !email) {
    throw new Error('Usage: node scripts/admin.js PROJECT_ID UID VERIFIED_EMAIL');
  }
  const app = initializeApp({projectId, credential: applicationDefault()});
  const auth = getAuth(app);
  const user = await auth.getUser(uid);
  if (user.disabled || !user.emailVerified || user.email?.toLowerCase() !== email.toLowerCase()) {
    throw new Error('Select an enabled user with a matching verified email.');
  }
  await auth.setCustomUserClaims(uid, {...user.customClaims, role: 'admin'});
  const db = getFirestore(app);
  const ref = db.doc('users/' + uid);
  await db.runTransaction(async tx => {
    const existing = await tx.get(ref);
    tx.set(ref, {
      email: user.email, displayName: user.displayName || '',
      role: 'admin', disabled: false,
      ...(!existing.exists && {createdAt: FieldValue.serverTimestamp()}),
      updatedAt: FieldValue.serverTimestamp(),
    }, {merge: true});
  });
  console.log('Admin enabled. Refresh access in Daymark.');
}
promote().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
