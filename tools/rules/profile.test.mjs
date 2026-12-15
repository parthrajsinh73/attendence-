import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, runTransaction, serverTimestamp, setLogLevel } from 'firebase/firestore';

if (!process.env.FIRESTORE_EMULATOR_HOST) throw Error('Run with the Firestore emulator.');
setLogLevel('error');
const env = await initializeTestEnvironment({
  projectId: 'demo-daymark',
  firestore: {rules: readFileSync(new URL('../../firestore.rules',import.meta.url),'utf8')},
});
const email = 'student@example.org';
const profile = {email,displayName:'Student',role:'student',disabled:false,createdAt:serverTimestamp()};
try {
  await env.clearFirestore();
  const db = env.authenticatedContext('student',{email}).firestore();
  const me = doc(db,'users/student');
  const catalog = doc(db,'cycles/current');
  await assertFails(getDoc(catalog));
  await assertFails(setDoc(doc(env.unauthenticatedContext().firestore(),'users/student'),profile));
  await assertFails(setDoc(doc(db,'users/other'),profile));
  await assertFails(setDoc(me,{...profile,role:'admin'}));
  await assertFails(setDoc(me,{...profile,email:'other@example.org'}));
  await assertFails(setDoc(me,{...profile,extra:true}));
  const open = () => runTransaction(db, async tx => {
    if (!(await tx.get(me)).exists()) tx.set(me,profile);
  });
  await assertSucceeds(open());
  await assertSucceeds(open());
  await assertSucceeds(getDoc(catalog));
  await assertSucceeds(setDoc(doc(db,'notificationSettings/student'),{
    userId:'student',reminders:{classes:true,evening:false,lead:10,minute:1200},
  }));
  await assertFails(updateDoc(me,{role:'admin'}));
  await assertFails(deleteDoc(me));
  await assertFails(getDoc(doc(db,'users/other')));
  await assertFails(setDoc(catalog,{name:'Test'}));
  await env.withSecurityRulesDisabled(async ctx=>{
    const trusted=ctx.firestore();
    await setDoc(doc(trusted,'users/admin'),{...profile,role:'admin'});
    await updateDoc(doc(trusted,'users/student'),{disabled:true});
  });
  await assertFails(updateDoc(me,{disabled:false}));
  await assertFails(getDoc(catalog));
  await assertFails(getDoc(doc(env.authenticatedContext('admin',{email}).firestore(),'users/student')));
  await assertSucceeds(getDoc(doc(env.authenticatedContext('admin',{email,role:'admin'}).firestore(),'users/student')));
  console.log('PASS: first and repeat login, reminders, account isolation, disabled users and admin claims');
  const admin=env.authenticatedContext('admin',{email,role:'admin'}).firestore();
  const edit=(client,path,values)=>runTransaction(client,async tx=>{
    const revision=doc(client,'catalogState/cycles');
    await tx.get(revision);
    const ref=doc(client,path);
    if(values) tx.set(ref,{...values,updatedAt:serverTimestamp()},{merge:true});
    else tx.delete(ref);
    tx.set(revision,{changedAt:serverTimestamp()},{merge:true});
  });
  const cycle={name:'Semester III',startDate:'2025-01-01',endDate:'2199-12-31',
    startAt:new Date('2025-01-01T00:00:00+05:30'),endExclusive:new Date('2200-01-01T00:00:00+05:30'),createdAt:serverTimestamp()};
  await assertFails(edit(env.authenticatedContext('other',{email}).firestore(),'cycles/current',cycle));
  await assertFails(edit(env.authenticatedContext('admin',{email}).firestore(),'cycles/current',cycle));
  await assertSucceeds(edit(admin,'cycles/current',cycle));
  await assertSucceeds(edit(admin,'cycles/current',{name:'Renamed'}));
  const subject={cycleId:'current',code:'CS',name:'Computing',type:'lecture',minimum:75,weeklyCount:0};
  await assertSucceeds(edit(admin,'subjects/cs',subject));
  await assertFails(edit(admin,'subjects/cs',{minimum:101}));
  await assertFails(edit(admin,'subjects/cs',{venue:1}));
  await assertFails(edit(admin,'subjects/cs',{venue:'x'.repeat(81)}));
  await assertSucceeds(edit(admin,'subjects/cs',{venue:'Room 204'}));
  await assertSucceeds(edit(admin,'subjects/lab',{...subject,code:'LAB',type:'lab',venue:'Lab 2'}));
  await assertSucceeds(edit(admin,'subjects/lab',null));
  const slot={cycleId:'current',subjectId:'cs',weekday:1,startMinute:540,endMinute:600,version:1};
  await assertSucceeds(edit(admin,'timetableSlots/s',slot));
  await assertFails(edit(admin,'timetableSlots/s',{endMinute:610,version:1}));
  await assertSucceeds(edit(admin,'timetableSlots/s',{endMinute:610,version:2}));
  const room = doc(admin,'timetableSlots/s');
  await assertFails(edit(admin,'timetableSlots/s',{venue:123,version:3}));
  await assertFails(edit(admin,'timetableSlots/s',{venue:'x'.repeat(81),version:3}));
  await assertSucceeds(edit(admin,'timetableSlots/s',{venue:'Block B, Room 204',version:3}));
  if ((await getDoc(room)).data().venue !== 'Block B, Room 204') throw Error('Room not saved');
  await assertFails(getDoc(doc(db,'timetableSlots/s'))); // Previously disabled student.
  const reader = env.authenticatedContext('reader',{email:'reader@example.org'}).firestore();
  await assertSucceeds(setDoc(doc(reader,'users/reader'),{...profile,email:'reader@example.org'}));
  const subjectRef = doc(reader,'subjects/cs');
  if ((await getDoc(subjectRef)).data().venue !== 'Room 204') throw Error('Missing subject venue');
  await assertFails(updateDoc(subjectRef,{venue:'Room 1',updatedAt:serverTimestamp()}));
  await assertSucceeds(edit(admin,'subjects/cs',{venue:''}));
  if ((await getDoc(subjectRef)).data().venue !== '') throw Error('Could not clear subject venue');
  console.log('PASS: subject venue creation, update, validation, read-only student access and clearing');
  await assertFails(edit(reader,'timetableSlots/s',{venue:'Wrong room',version:4}));
  await assertFails(updateDoc(doc(reader,'timetableSlots/s'),{venue:'Wrong room',version:4,updatedAt:serverTimestamp()}));
  await assertSucceeds(edit(admin,'timetableSlots/s',{venue:'Lab 3',version:4}));
  if ((await getDoc(doc(reader,'timetableSlots/s'))).data().venue !== 'Lab 3') throw Error('Room not updated');
  await assertSucceeds(edit(admin,'timetableSlots/s',{venue:'',version:5}));
  if ((await getDoc(room)).data().venue !== '') throw Error('Room not cleared');
  await assertSucceeds(edit(admin,'timetableSlots/withVenue',{...slot,weekday:2,venue:'Hall A'}));
  await assertSucceeds(edit(admin,'timetableSlots/withVenue',null));
  console.log('PASS: optional venues, validation, student read-only access, edit and clear');
  const change={cycleId:'current',date:'2026-12-14',slotId:'s',kind:'cancellation',reason:'',version:1};
  const prefix='timetableExceptions/current_2026-12-14_';
  await assertSucceeds(edit(admin,prefix+'s',change));
  await assertSucceeds(edit(admin,prefix+'s',null));
  await assertSucceeds(edit(admin,prefix+'holiday',{...change,slotId:null,kind:'holiday',reason:'Break'}));
  await assertSucceeds(edit(admin,prefix+'holiday',null));
  await assertSucceeds(edit(admin,'timetableSlots/s',null));
  await assertSucceeds(edit(admin,'subjects/cs',null));
  await env.withSecurityRulesDisabled(async ctx=>{
    await setDoc(doc(ctx.firestore(),'cycles/past'),{...cycle,endExclusive:new Date('2025-12-31')});
  });
  await assertFails(edit(admin,'cycles/past',cycle));
  await assertFails(edit(admin,'subjects/past',{...subject,cycleId:'past'}));
  console.log('PASS: admin scheduling, version checks, archive restrictions and claim enforcement');
} finally {
  await env.cleanup();
}
