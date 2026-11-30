'use strict';
// FB-A8 (#39) 年級欄位與 FB-A10 (#51) 開學日設定的 rules 測試。只用合成資料。
const {before,after,beforeEach,test}=require('node:test');
const {readFileSync}=require('node:fs');
const {initializeTestEnvironment,assertSucceeds,assertFails}=require('@firebase/rules-unit-testing');
const {doc,setDoc,writeBatch,serverTimestamp}=require('firebase/firestore');
let env;
const trace=JSON.parse(readFileSync('roster-planner-traces.json','utf8'));
function val(v){if(v===trace.timestampMarker)return serverTimestamp();if(Array.isArray(v))return v.map(val);if(v&&typeof v==='object')return Object.fromEntries(Object.entries(v).map(([k,x])=>[k,val(x)]));return v;}
function plan(){return structuredClone(trace.transactions[0]);}
function commit(step){const db=env.authenticatedContext(step.uid).firestore(),b=writeBatch(db);for(const w of step.writes)b.set(doc(db,w.path),val(w.data),{merge:w.merge});return b.commit();}
before(async()=>env=await initializeTestEnvironment({projectId:'demo-yellow-ribbon-roster',firestore:{host:'127.0.0.1',port:Number(process.env.ROSTER_RULES_PORT||8190),rules:readFileSync('../roster.rules','utf8')}}));
after(async()=>env?.cleanup());
beforeEach(async()=>{await env.clearFirestore();await env.withSecurityRulesDisabled(async c=>{const db=c.firestore();for(const [p,d] of Object.entries(trace.fixtures))await setDoc(doc(db,p),val(d));});});

let seq=0;
// 一次 updateProfile：學生主檔、summary（可省略）與收據，同一批寫入。
function profile(fields,{summary=fields,uid='m',revision=2}={}){
  const db=env.authenticatedContext(uid).firestore(),b=writeBatch(db),op='grade_'+(++seq);
  b.update(doc(db,'students/s0'),{...fields,revision,updatedBy:uid,updatedAt:serverTimestamp(),lastOperationId:op});
  if(summary)b.update(doc(db,'student_summaries/s0'),summary);
  b.set(doc(db,'record_operations/'+op),{uid,hash:'a'.repeat(64),action:'updateProfile',result:{studentId:'s0',revision,locationIds:['A']},locationIds:['A'],createdAt:serverTimestamp()});
  return b.commit();
}

test('grade and school year save together with the mirrored summary',async()=>{await commit(plan());await assertSucceeds(profile({grade:3,gradeSchoolYear:115}));});
for(const [label,fields] of Object.entries({gradeZero:{grade:0,gradeSchoolYear:115},gradeThirteen:{grade:13,gradeSchoolYear:115},gradeString:{grade:'3',gradeSchoolYear:115},gradeFraction:{grade:2.5,gradeSchoolYear:115},yearTooSmall:{grade:3,gradeSchoolYear:99},yearString:{grade:3,gradeSchoolYear:'115'},gradeWithoutYear:{grade:3},yearWithoutGrade:{gradeSchoolYear:115}}))
  test('grade rejects '+label,async()=>{await commit(plan());await assertFails(profile(fields));});
test('grade change must update the summary in the same write',async()=>{await commit(plan());await assertFails(profile({grade:3,gradeSchoolYear:115},{summary:null}));});
test('summary grade must match the student',async()=>{await commit(plan());await assertFails(profile({grade:3,gradeSchoolYear:115},{summary:{grade:4,gradeSchoolYear:115}}));});
test('summary grade cannot be written on its own',async()=>{await commit(plan());const db=env.authenticatedContext('m').firestore();const b=writeBatch(db);b.update(doc(db,'student_summaries/s0'),{grade:3,gradeSchoolYear:115});await assertFails(b.commit());});
test('older app name-only update still works for a student with a grade',async()=>{await commit(plan());await assertSucceeds(profile({grade:3,gradeSchoolYear:115}));await assertSucceeds(profile({name:'renamed'},{revision:3}));});
test('grade can be cleared together with its school year',async()=>{await commit(plan());await assertSucceeds(profile({grade:3,gradeSchoolYear:115}));await assertSucceeds(profile({grade:null,gradeSchoolYear:null},{revision:3}));});
test('enrollment can include a grade mirrored into the summary',async()=>{const step=plan();for(const w of step.writes)if(w.path==='students/s0'||w.path==='student_summaries/s0')Object.assign(w.data,{grade:1,gradeSchoolYear:115});await assertSucceeds(commit(step));});
test('enrollment rejects a summary grade that differs from the student',async()=>{const step=plan();step.writes.find(w=>w.path==='students/s0').data.grade=1;step.writes.find(w=>w.path==='students/s0').data.gradeSchoolYear=115;step.writes.find(w=>w.path==='student_summaries/s0').data.grade=2;step.writes.find(w=>w.path==='student_summaries/s0').data.gradeSchoolYear=115;await assertFails(commit(step));});

function schoolYear(uid,data){const db=env.authenticatedContext(uid).firestore();return setDoc(doc(db,'app_config/school_year'),{updatedBy:uid,updatedAt:serverTimestamp(),...data});}
test('manager sets the school start date',async()=>{await assertSucceeds(schoolYear('m',{startMonth:8,startDay:30}));await assertSucceeds(schoolYear('m',{startMonth:2,startDay:28}));});
test('teacher cannot set the school start date',async()=>{await assertFails(schoolYear('t',{startMonth:8,startDay:30}));});
for(const [label,data] of Object.entries({feb29:{startMonth:2,startDay:29},apr31:{startMonth:4,startDay:31},month13:{startMonth:13,startDay:1},day0:{startMonth:9,startDay:0},stringMonth:{startMonth:'9',startDay:1},extraKey:{startMonth:9,startDay:1,note:'x'},forgedActor:{startMonth:9,startDay:1,updatedBy:'t'}}))
  test('school start date rejects '+label,async()=>{await assertFails(schoolYear('m',data));});
test('other app_config documents stay read-only',async()=>{const db=env.authenticatedContext('m').firestore();await assertFails(setDoc(doc(db,'app_config/roster'),{status:'enabled',clientWritesEnabled:true}));});
