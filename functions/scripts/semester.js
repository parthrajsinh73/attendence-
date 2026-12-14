'use strict';

const {initializeApp, applicationDefault} = require('firebase-admin/app');

async function seed() {
  const [projectId, startDate, endDate] = process.argv.slice(2);
  if (!projectId || !startDate || !endDate) {
    throw new Error('Usage: node scripts/semester.js PROJECT_ID YYYY-MM-DD YYYY-MM-DD');
  }
  initializeApp({projectId, credential: applicationDefault()});
  const {changeCycle, changeSubject, containsWeekday} = require('../catalog');
  const {changeTimetable} = require('../timetable');
  const {id} = await changeCycle({name: 'Semester III', startDate, endDate});
  let scheduled = 0;
  for (const [name, code, type, days, hour, duration] of [
    ['Discrete Mathematics', 'MA301', 'lecture', [1, 2, 4, 5], 9, 50],
    ['Data Structures', 'CS301', 'lecture', [1, 3, 5], 10, 50],
    ['Data Structures Lab', 'CS311', 'lab', [2, 4], 13, 100],
  ]) {
    const subject = await changeSubject({cycleId: id, name, code, type, weeklyCount: days.length, minimum: 75});
    for (const weekday of days) {
      if (!containsWeekday(startDate, endDate, weekday)) continue;
      await changeTimetable({action: 'saveSlot', cycleId: id, subjectId: subject.id,
        weekday, startMinute: hour * 60, endMinute: hour * 60 + duration});
      scheduled++;
    }
  }
  console.log('Scheduled weekly sessions:', scheduled);
  console.log('Created Semester III and three subjects. Cycle ID:', id);
}
seed().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
