'use strict';

const {createHash} = require('node:crypto');
const {getMessaging} = require('firebase-admin/messaging');
const {FieldPath} = require('firebase-admin/firestore');
const {db, stamp, str, requireThat, callable} = require('./access');

function deviceRef(fid) {
  return db.collection('devices').doc(createHash('sha256').update(fid).digest('hex'));
}

exports.updateAnnouncements = callable(async (data, uid) => {
  const settings = db.doc('notificationSettings/' + uid);
  if (data.action === 'disable') {
    await settings.set({userId: uid, announcements: false, updatedAt: stamp()}, {merge: true});
    const devices = await db.collection('devices').where('userId', '==', uid).get();
    await Promise.allSettled(devices.docs.map(d => d.ref.delete({lastUpdateTime: d.updateTime})));
    return {enabled: false};
  }
  const fid = str(data.fid, 128, 'installation ID');
  requireThat(/^[A-Za-z0-9_-]{20,128}$/.test(fid), 'Invalid installation ID.');
  const ref = deviceRef(fid);
  return db.runTransaction(async tx => {
    const [preference, device] = await tx.getAll(settings, ref);
    if (data.action === 'detach') {
      if (device.get('userId') === uid) tx.delete(ref);
      return {enabled: false};
    }
    requireThat(['enable', 'sync'].includes(data.action), 'Unknown action.');
    if (data.action === 'enable') {
      tx.set(settings, {userId: uid, announcements: true, updatedAt: stamp()}, {merge: true});
    } else if (preference.get('announcements') !== true) {
      if (device.exists) tx.delete(ref);
      return {enabled: false};
    }
    tx.set(ref, {fid, userId: uid, updatedAt: stamp()});
    return {enabled: true};
  });
}, false);

exports.broadcast = callable(async data => {
  const title = str(data.title, 80, 'title');
  const body = str(data.body, 500, 'message');
  const page = db.collection('devices').orderBy(FieldPath.documentId()).limit(400);
  let cursor;
  let accepted = 0, failed = 0;
  do {
    const snapshot = await (cursor ? page.startAfter(cursor) : page).get();
    if (snapshot.empty) break;
    const ids = [...new Set(snapshot.docs.map(d => d.get('userId')))];
    const refs = ids.flatMap(uid => [db.doc('users/' + uid), db.doc('notificationSettings/' + uid)]);
    const records = await db.getAll(...refs);
    const enabled = new Set(ids.filter((uid, i) =>
      records[i * 2].get('disabled') === false && records[i * 2 + 1].get('announcements') === true));
    const batch = snapshot.docs.filter(d => enabled.has(d.get('userId')));
    if (batch.length) {
      const result = await getMessaging().sendEachForMulticast({
        fids: batch.map(d => d.get('fid')), notification: {title, body},
        android: {ttl: 86400000, notification: {channelId: 'announcements', icon: 'ic_notice'}},
      });
      accepted += result.successCount;
      failed += result.failureCount;
      const stale = result.responses.flatMap((item, i) =>
        ['messaging/installation-id-not-registered', 'messaging/registration-token-not-registered',
          'messaging/invalid-registration-token']
          .includes(item.error?.code) ? [batch[i]] : []);
      await Promise.allSettled(stale.map(d => d.ref.delete({lastUpdateTime: d.updateTime})));
    }
    cursor = snapshot.size === 400 ? snapshot.docs.at(-1) : null;
  } while (cursor);
  return {accepted, failed};
});
