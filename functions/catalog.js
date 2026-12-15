'use strict';

const {Timestamp} = require('firebase-admin/firestore');
const {db, stamp, requireThat, id, str, callable} = require('./access');

const campusOffset = 330 * 60000;
const today = () => new Date(Date.now() + campusOffset).toISOString().slice(0, 10);
const cycles = db.collection('cycles');
const subjects = db.collection('subjects');

function date(raw) {
  const value = str(raw, 10, 'date');
  requireThat(/^\d{4}-\d\d-\d\d$/.test(value) &&
    Number.isFinite(Date.parse(value)) && new Date(value).toISOString().slice(0, 10) === value,
    'Use a valid calendar date.');
  return value;
}
function number(value, min, max, name) {
  requireThat(Number.isInteger(value) && value >= min && value <= max,
    name + ' must be between ' + min + ' and ' + max + '.');
  return value;
}
function editable(doc) {
  requireThat(doc.exists, 'Semester not found.', 'not-found');
  requireThat(doc.get('endDate') >= today(), 'Archived semesters are read-only.', 'failed-precondition');
}
async function noReferences(tx, field, value, collections) {
  for (const name of collections) {
    const found = await tx.get(db.collection(name).where(field, '==', value).limit(1));
    requireThat(found.empty, 'Remove dependent items first. Attendance history cannot be deleted here.',
      'failed-precondition');
  }
}

async function changeCycle(data) {
  const removing = data.action === 'deleteCycle';
  const ref = data.id ? cycles.doc(id(data.id)) : cycles.doc();
  requireThat(!removing || data.id, 'Select a semester.');
  return db.runTransaction(async tx => {
    // All writers contend on this document even if both queries initially return no cycles.
    const guard = db.doc('catalogState/cycles');
    await tx.get(guard);
    const all = await tx.get(cycles);
    const current = all.docs.find(c => c.id === ref.id);
    if (data.id) {
      requireThat(current, 'Semester no longer exists.', 'not-found');
      editable(current);
    }
    if (removing) {
      requireThat(current.get('startDate') > today(), 'Only empty future semesters can be deleted.',
        'failed-precondition');
      await noReferences(tx, 'cycleId', ref.id, ['subjects', 'timetableSlots', 'timetableExceptions',
        'attendanceRecords', 'attendanceAdjustments']);
      tx.delete(ref);
    } else {
      const name = str(data.name, 80, 'semester name');
      const startDate = date(data.startDate);
      const endDate = date(data.endDate);
      requireThat(startDate <= endDate && endDate >= today(),
        'Choose a valid range ending today or later.');
      if (current && current.get('startDate') <= today()) {
        requireThat(startDate <= current.get('startDate'),
          'An active semester cannot lose days already in progress.', 'failed-precondition');
      }
      if (current && (current.get('startDate') !== startDate || current.get('endDate') !== endDate)) {
        const changes = await tx.get(db.collection('timetableExceptions').where('cycleId', '==', ref.id));
        requireThat(changes.docs.every(d => d.get('date') >= startDate && d.get('date') <= endDate),
          'Restore the timetable exceptions outside these dates first.', 'failed-precondition');
        const slots = await tx.get(db.collection('timetableSlots').where('cycleId', '==', ref.id));
        requireThat(slots.docs.every(d => containsWeekday(startDate, endDate, d.get('weekday'))),
          'These dates exclude a scheduled weekday. Adjust the timetable first.', 'failed-precondition');
      }
      requireThat(!all.docs.some(c => c.id !== ref.id &&
        c.get('startDate') <= endDate && c.get('endDate') >= startDate),
        'Dates overlap another semester. Choose different dates.', 'already-exists');
      tx.set(ref, {
        name, startDate, endDate,
        startAt: Timestamp.fromMillis(Date.parse(startDate) - campusOffset),
        endExclusive: Timestamp.fromMillis(Date.parse(endDate) + 86400000 - campusOffset),
        updatedAt: stamp(), ...(!current && {createdAt: stamp()}),
      }, {merge: true});
    }
    tx.set(guard, {changedAt: stamp()}, {merge: true});
    return {id: ref.id};
  });
}

async function changeSubject(data) {
  const cycleRef = cycles.doc(id(data.cycleId));
  const ref = data.id ? subjects.doc(id(data.id)) : subjects.doc();
  return db.runTransaction(async tx => {
    const cycle = await tx.get(cycleRef);
    editable(cycle);
    const existing = await tx.get(ref);
    if (data.id) {
      requireThat(existing.exists && existing.get('cycleId') === cycleRef.id,
        'Subject not found in this semester.', 'not-found');
    }
    if (data.action === 'deleteSubject') {
      requireThat(data.id, 'Select a subject.');
      await noReferences(tx, 'subjectId', ref.id, ['timetableSlots', 'attendanceRecords', 'attendanceAdjustments']);
      tx.delete(ref);
    } else {
      const name = str(data.name, 90, 'subject name');
      const code = str(data.code, 20, 'subject code').toUpperCase();
      const type = data.type;
      requireThat(['lecture', 'lab'].includes(type), 'Choose lecture or lab.');
      const weeklyCount = number(data.weeklyCount, 0, 99, 'Weekly count');
      if (existing.exists && weeklyCount > 0) {
        const slots = await tx.get(db.collection('timetableSlots').where('subjectId', '==', ref.id));
        requireThat(slots.size <= weeklyCount, 'Remove excess weekly slots before lowering this count.',
          'failed-precondition');
      }
      const minimum = number(data.minimum, 0, 100, 'Minimum attendance');
      const others = await tx.get(subjects.where('cycleId', '==', cycleRef.id));
      requireThat(!others.docs.some(d => d.id !== ref.id && d.get('code') === code),
        'That code is already in use this semester.', 'already-exists');
      tx.set(ref, {cycleId: cycleRef.id, code, name, type, weeklyCount, minimum,
        ...(data.venue === undefined ? {} : {venue: str(data.venue, 80, 'venue', false)}),
        updatedAt: stamp(), ...(!existing.exists && {createdAt: stamp()})}, {merge: true});
    }
    tx.update(cycleRef, {updatedAt: stamp()});
    return {id: ref.id};
  });
}

exports.manageCatalog = callable(data => {
  if (['saveCycle', 'deleteCycle'].includes(data.action)) return changeCycle(data);
  requireThat(['saveSubject', 'deleteSubject'].includes(data.action), 'Unknown action.');
  return changeSubject(data);
});
exports.changeCycle = changeCycle;
exports.changeSubject = changeSubject;
exports.editable = editable;
exports.today = today;


function containsWeekday(start, end, weekday) {
  const startMs = Date.parse(start);
  const offset = (weekday - new Date(startMs).getUTCDay() + 7) % 7;
  return startMs + offset * 86400000 <= Date.parse(end);
}
exports.containsWeekday = containsWeekday;
exports.date = date;
exports.number = number;
