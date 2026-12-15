'use strict';

const {db, stamp, id, str, requireThat, callable} = require('./access');
const {editable, number, date, containsWeekday} = require('./catalog');

const slots = db.collection('timetableSlots');
const exceptions = db.collection('timetableExceptions');

function checkVersion(doc, data) {
  requireThat(doc.exists && doc.get('cycleId') === data.cycleId,
    'The item is no longer in this semester.', 'not-found');
  requireThat(doc.get('version') === data.version,
    'Someone changed this item. Reopen it and try again.', 'aborted');
}

async function changeSlot(tx, cycle, data) {
  const removing = data.action === 'deleteSlot';
  requireThat(!removing || data.slotId, 'Select a slot.');
  const ref = data.slotId ? slots.doc(id(data.slotId)) : slots.doc();
  const previous = data.slotId ? await tx.get(ref) : null;
  if (previous) checkVersion(previous, data);
  const moves = previous && (data.weekday !== previous.get('weekday') ||
    data.subjectId !== previous.get('subjectId'));
  if (removing || moves) {
    const linked = await tx.get(db.collection('attendanceRecords').where('slotId', '==', ref.id).limit(1));
    requireThat(linked.empty, 'This weekly slot already has attendance. Its subject and day are fixed.',
      'failed-precondition');
    const cancelled = await tx.get(exceptions.where('slotId', '==', ref.id).limit(1));
    requireThat(cancelled.empty, 'Restore this slot’s cancellations under Date changes first.',
      'failed-precondition');
  }
  if (removing) {
    tx.delete(ref);
    return ref.id;
  }
  const weekday = number(data.weekday, 1, 7, 'Weekday');
  const startMinute = number(data.startMinute, 0, 1438, 'Start time');
  const endMinute = number(data.endMinute, 1, 1439, 'End time');
  requireThat(endMinute > startMinute, 'Choose an end time after the start.');
  requireThat(containsWeekday(cycle.get('startDate'), cycle.get('endDate'), weekday),
    'That weekday does not occur during the semester.');
  const subjectId = id(data.subjectId);
  const subject = await tx.get(db.collection('subjects').doc(subjectId));
  requireThat(subject.exists && subject.get('cycleId') === cycle.id,
    'Select a subject from this semester.', 'failed-precondition');
  const all = await tx.get(slots.where('cycleId', '==', cycle.id));
  const others = all.docs.filter(doc => doc.id !== ref.id);
  requireThat(!others.some(doc => doc.get('weekday') === weekday &&
    doc.get('startMinute') < endMinute && doc.get('endMinute') > startMinute),
    'Another session already uses this time.', 'already-exists');
  requireThat(subject.get('weeklyCount') === 0 || others.filter(doc => doc.get('subjectId') === subjectId).length < subject.get('weeklyCount'),
    'All weekly sessions are assigned. Increase the count in Subjects to add another.',
    'failed-precondition');
  tx.set(ref, {
    cycleId: cycle.id, subjectId, weekday, startMinute, endMinute,
    venue: data.venue === undefined ? (previous?.get('venue') ?? '') : str(data.venue, 80, 'venue', false),
    version: previous ? previous.get('version') + 1 : 1,
    createdAt: previous ? previous.get('createdAt') : stamp(), updatedAt: stamp(),
  });
  return ref.id;
}

async function changeDate(tx, cycle, data) {
  const day = date(data.date);
  requireThat(day >= cycle.get('startDate') && day <= cycle.get('endDate'),
    'Choose a date within this semester.');
  const slotId = data.slotId == null ? null : id(data.slotId);
  const kind = slotId ? 'cancellation' : 'holiday';
  const dayId = cycle.id + '_' + day;
  const ref = exceptions.doc(dayId + '_' + (slotId || 'holiday'));
  const current = await tx.get(ref);
  if (data.action === 'restore') {
    checkVersion(current, data);
    tx.delete(ref);
    return ref.id;
  }
  if (current.exists) {
    checkVersion(current, data);
  } else {
    requireThat(data.version == null, 'This date change has been removed. Reopen the day.', 'aborted');
  }
  if (slotId) {
    const slot = await tx.get(slots.doc(slotId));
    requireThat(slot.exists && slot.get('cycleId') === cycle.id &&
      slot.get('weekday') === (new Date(day).getUTCDay() || 7),
      'That session does not run on the chosen date.', 'failed-precondition');
    requireThat(slot.get('version') === data.slotVersion,
      'The weekly slot changed. Reopen the date.', 'aborted');
    const holiday = await tx.get(exceptions.doc(dayId + '_holiday'));
    requireThat(!holiday.exists, 'This is already a holiday.', 'failed-precondition');
  }
  const reason = str(data.reason || '', 100, 'reason', kind === 'holiday');
  tx.set(ref, {
    cycleId: cycle.id, date: day, slotId, kind, reason,
    version: current.exists ? current.get('version') + 1 : 1,
    updatedAt: stamp(),
  });
  return ref.id;
}

async function changeTimetable(data) {
  requireThat(['saveSlot', 'deleteSlot', 'exception', 'restore'].includes(data.action),
    'Unknown timetable action.');
  const cycleRef = db.collection('cycles').doc(id(data.cycleId));
  return db.runTransaction(async tx => {
    // The cycle is the shared write lock for slot, subject, exception and date edits.
    const cycle = await tx.get(cycleRef);
    editable(cycle);
    const changedId = ['saveSlot', 'deleteSlot'].includes(data.action)
      ? await changeSlot(tx, cycle, data)
      : await changeDate(tx, cycle, data);
    tx.update(cycleRef, {updatedAt: stamp()});
    return {id: changedId};
  });
}

exports.changeTimetable = changeTimetable;
exports.manageTimetable = callable(changeTimetable);
