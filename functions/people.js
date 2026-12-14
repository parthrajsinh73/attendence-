'use strict';

const {randomBytes} = require('node:crypto');
const {db, auth, stamp, requireThat, id, str, callable} = require('./access');

const profileRef = uid => db.doc('users/' + id(uid));
function summary(user) {
  return {
    uid: user.uid, email: user.email || '', name: user.displayName || '',
    disabled: user.disabled, verified: user.emailVerified,
    role: user.customClaims?.role === 'admin' ? 'admin' : 'student',
  };
}
async function directory({query, cursor}) {
  const needle = str(query ?? '', 180, 'search', false).toLowerCase();
  let token = cursor ? str(cursor, 4096, 'cursor') : undefined;
  const members = [];
  // A cursor always points after a whole Auth page, including accounts with no profile yet.
  for (let page = 0; page < 12; page++) {
    const result = await auth.listUsers(40, token);
    for (const item of result.users.map(summary)) {
      if ([item.name, item.email, item.uid].some(x => x.toLowerCase().includes(needle))) {
        members.push(item);
      }
    }
    token = result.pageToken;
    if (!token || members.length >= 25 || !needle) break;
  }
  return {members, cursor: token || null};
}

async function createAccount(data) {
  const email = str(data.email, 254, 'email');
  const name = str(data.name, 90, 'name');
  // No reusable initial password is disclosed to the administrator.
  const user = await auth.createUser({
    email, displayName: name, password: randomBytes(32).toString('base64url') + 'aA1!',
  });
  try {
    await auth.setCustomUserClaims(user.uid, {role: 'student'});
    await profileRef(user.uid).create({
      email: user.email, displayName: name, role: 'student', disabled: false, createdAt: stamp(),
    });
  } catch (error) {
    await auth.deleteUser(user.uid);
    throw error;
  }
  return summary(user);
}

async function clearDevices(uid) {
  const devices = await db.collection('devices').where('userId', '==', uid).get();
  await Promise.all(devices.docs.map(doc => doc.ref.delete({lastUpdateTime: doc.updateTime})));
}

exports.manageUsers = callable(async (data, actor) => {
  const {action} = data;
  if (action === 'list') return directory(data);
  if (action === 'create') return createAccount(data);
  const uid = id(data.uid);
  requireThat(uid !== actor, 'You cannot change your own access.', 'failed-precondition');
  requireThat(['role', 'disable', 'enable', 'delete'].includes(action), 'Unknown action.');
  const original = await auth.getUser(uid);
  const target = profileRef(uid);
  const oldRole = summary(original).role;
  const role = action === 'role' ? data.role : oldRole;
  requireThat(['admin', 'student'].includes(role), 'Choose a valid role.');
  if (action === 'role' && role === 'admin') {
    requireThat(original.emailVerified && !original.disabled,
      'Enable this account and verify its email before granting admin access.', 'failed-precondition');
  }
  const disabled = action === 'enable' ? false :
    action === 'role' ? original.disabled : true;
  // Serialize changes to a single account. Reading the actor in the same transaction
  // also prevents two administrators removing one another concurrently.
  const lock = randomBytes(16).toString('hex');
  await db.runTransaction(async tx => {
    const [source, current] = await tx.getAll(profileRef(actor), target);
    requireThat(source.get('role') === 'admin' && source.get('disabled') === false &&
      !(source.get('lockUntil') > Date.now()),
      'Refresh your access.', 'permission-denied');
    requireThat(!(current.get('lockUntil') > Date.now()),
      'Another update is in progress. Please retry later.', 'aborted');
    tx.set(target, {
      email: original.email || '', displayName: original.displayName || '',
      role: oldRole, disabled: disabled || original.disabled, lock, lockUntil: Date.now() + 200000,
      ...(!current.exists && {createdAt: stamp()}),
    }, {merge: true});
  });
  try {
    if (action === 'delete') {
      await auth.updateUser(uid, {disabled: true});
      await clearDevices(uid);
      await db.doc('notificationSettings/' + uid).delete();
      await auth.deleteUser(uid);
      await target.delete();
      return {deleted: true};
    }
    if (action === 'role' || !original.customClaims?.role) {
      await auth.setCustomUserClaims(uid, {...original.customClaims, role});
    }
    if (action !== 'role') await auth.updateUser(uid, {disabled});
    if (disabled) {
      await auth.revokeRefreshTokens(uid);
      await clearDevices(uid);
    }
    return {updated: true};
  } finally {
    // Reconcile against Auth even if a later operation failed. Fail closed on an outage.
    const actual = await auth.getUser(uid).catch(error => {
      if (error.code === 'auth/user-not-found') return null;
      throw error;
    });
    await db.runTransaction(async tx => {
      const profile = await tx.get(target);
      if (profile.get('lock') !== lock) return;
      if (!actual) {
        tx.delete(target);
        return;
      }
      tx.update(target, {
        role: summary(actual).role, disabled: actual.disabled, updatedAt: stamp(),
        lock: null, lockUntil: 0,
      });
    });
  }
});

exports.adminOverview = callable(async () => {
  const names = ['users', 'cycles', 'subjects', 'timetableSlots', 'timetableExceptions', 'attendanceRecords',
    'attendanceAdjustments', 'notificationSettings', 'devices', 'catalogState'];
  const counts = await Promise.all(names.map(async name =>
    [name, (await db.collection(name).count().get()).data().count]));
  let total = 0, disabled = 0, admins = 0, token;
  do {
    const page = await auth.listUsers(1000, token);
    for (const user of page.users) {
      total++;
      if (user.disabled) disabled++;
      if (user.customClaims?.role === 'admin' && !user.disabled) admins++;
    }
    token = page.pageToken;
  } while (token);
  return {total, disabled, admins, counts: Object.fromEntries(counts)};
});
