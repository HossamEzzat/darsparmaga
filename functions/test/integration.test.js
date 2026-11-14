process.env.GCLOUD_PROJECT = "demo-genuis";
process.env.FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080";
process.env.OWNER_UID = "teacher";
const { test, before } = require("node:test");
const assert = require("node:assert/strict");
const f = require("../src/index");
const { getFirestore } = require("firebase-admin/firestore");
const db = getFirestore();
const run = (name, data, uid = "teacher") =>
  f[name].run({ data, auth: uid ? { uid } : undefined });
let year, group, student, session, exam, homework, reward;
before(async () => {
  await fetch(
    "http://127.0.0.1:8080/emulator/v1/projects/demo-genuis/databases/(default)/documents",
    { method: "DELETE" },
  );
});
test("complete academic and points lifecycle", async () => {
  await assert.rejects(() =>
    run("saveRecord", { collection: "students", data: {} }, "stranger"),
  );
  year = (
    await run("saveRecord", {
      collection: "academicYears",
      data: {
        name: "عام اختبار",
        startDate: "2026-01-01",
        endDate: "2026-12-31",
      },
    })
  ).id;
  group = (
    await run("saveRecord", {
      collection: "groups",
      data: { name: "مجموعة اختبار", academicYearId: year, schedule: "السبت" },
    })
  ).id;
  student = (
    await run("saveRecord", {
      collection: "students",
      data: {
        name: "طالب اختبار",
        code: "TEST1",
        enrollmentDate: "2026-11-07",
      },
    })
  ).id;
  await assert.rejects(() =>
    run("saveRecord", {
      collection: "students",
      data: { name: "مكرر", code: "TEST1", enrollmentDate: "2026-11-07" },
    }),
  );
  await run("saveRecord", {
    collection: "enrollments",
    data: { studentId: student, academicYearId: year, groupId: group },
  });
  await assert.rejects(()=>run('saveRecord',{collection:'terms',data:{name:'خارج العام',academicYearId:year,startDate:'2025-09-01',endDate:'2026-06-30'}}));
  const term=(await run('saveRecord',{collection:'terms',data:{name:'الفصل',academicYearId:year,startDate:'2026-09-01',endDate:'2026-12-31'}})).id;
  await assert.rejects(()=>run('saveRecord',{collection:'sessions',data:{title:'خارج الفصل',academicYearId:year,groupId:group,termId:term,date:'2026-08-01',startTime:'09:00',endTime:'10:00'}}));
  session = (
    await run("saveRecord", {
      collection: "sessions",
      data: {
        title: "الدرس",
        academicYearId: year,
        groupId: group,
        date: "2026-11-07",
        startTime: "10:00",
        endTime: "11:00",
      },
    })
  ).id;
  await run("saveAcademicRecords", {
    mode: "attendance",
    sourceCollection: "sessions",
    sourceId: session,
    rows: [{ studentId: student, status: "present" }],
  });
  await run("saveAcademicRecords", {
    mode: "attendance",
    sourceCollection: "sessions",
    sourceId: session,
    rows: [
      {
        studentId: student,
        status: "late",
        updatedAt: (
          await db.collection("attendanceRecords").get()
        ).docs[0].data().updatedAt,
      },
    ],
  });
  assert.equal((await db.collection("attendanceRecords").get()).size, 1);
  exam = (
    await run("saveRecord", {
      collection: "exams",
      data: {
        title: "اختبار",
        academicYearId: year,
        groupId: group,
        date: "2026-11-07",
        maxScore: 20,
      },
    })
  ).id;
  await assert.rejects(() =>
    run("saveAcademicRecords", {
      mode: "exam",
      sourceCollection: "exams",
      sourceId: exam,
      rows: [{ studentId: student, status: "present", score: 21 }],
    }),
  );
  await run("saveAcademicRecords", {
    mode: "exam",
    sourceCollection: "exams",
    sourceId: exam,
    rows: [{ studentId: student, status: "present", score: 18 }],
  });
  homework = (
    await run("saveRecord", {
      collection: "homework",
      data: {
        title: "واجب",
        academicYearId: year,
        groupId: group,
        dueDate: "2026-11-07",
        maxScore: 10,
      },
    })
  ).id;
  await run("saveAcademicRecords", {
    mode: "homework",
    sourceCollection: "homework",
    sourceId: homework,
    rows: [{ studentId: student, status: "submitted", score: 8 }],
  });
  const pointData = {
    studentId: student,
    academicYearId: year,
    amount: 100,
    reason: "مشاركة",
    requestId: "same-request",
  };
  const [first, second] = await Promise.all([
    run("adjustPoints", pointData),
    run("adjustPoints", pointData),
  ]);
  assert.equal(first.id, second.id);
  assert.equal((await db.collection("pointTransactions").get()).size, 1);
  await assert.rejects(() =>
    run("adjustPoints", { ...pointData, amount: 101 }),
  );
  reward = (
    await run("saveRecord", {
      collection: "rewards",
      data: { name: "مكافأة", cost: 60 },
    })
  ).id;
  const redemptions = await Promise.allSettled([
    run("redeemReward", {
      studentId: student,
      academicYearId: year,
      rewardId: reward,
      requestId: "reward1",
    }),
    run("redeemReward", {
      studentId: student,
      academicYearId: year,
      rewardId: reward,
      requestId: "reward2",
    }),
  ]);
  assert.equal(redemptions.filter((r) => r.status === "fulfilled").length, 1);
  const correction = await run("adjustPoints", {
    ...pointData,
    amount: 10,
    requestId: "correction",
  });
  await run("reversePoints", {
    studentId: student,
    academicYearId: year,
    transactionId: correction.id,
    reason: "تصحيح",
    requestId: "reverse1",
  });
  await assert.rejects(() =>
    run("reversePoints", {
      studentId: student,
      academicYearId: year,
      transactionId: correction.id,
      reason: "تصحيح",
      requestId: "reverse2",
    }),
  );
  const report = await run("generateReport", {
    year,
    from: "2026-01-01",
    to: "2026-12-31",
  });
  assert.equal(report.totalStudents, 1);
  assert.equal(report.students[0].examAverage, 90);
  assert.equal(report.students[0].balance, 40);
  assert.equal(report.attendance, 100);
  const backup = await run("exportBackup", {});
  assert.equal(backup.version, 1);
  await assert.rejects(() => run("restoreBackup", backup));
});
test('automatic points are atomic, versioned, immutable and keep rule snapshots', async () => {
  await run('savePointsRules',{pointsRules:[{mode:'attendance',status:'present',enabled:true,amount:10,minimumPercentage:0}]});
  const source=(await run('saveRecord',{collection:'sessions',data:{title:'قاعدة',academicYearId:year,groupId:group,date:'2026-11-08',startTime:'10:00',endTime:'11:00'}})).id;
  const payload={mode:'attendance',sourceCollection:'sessions',sourceId:source,rows:[{studentId:student,status:'present'}]};
  await run('saveAcademicRecords',payload);
  const query=db.collection('attendanceRecords').where('sourceId','==',source);
  let record=(await query.get()).docs[0].data();
  assert.equal(record.autoAmount,10);
  const automatic=(await db.collection('pointTransactions').where('sourceType','==','academicRule').get()).docs;
  assert.equal(automatic.length,1);
  await assert.rejects(()=>run('reversePoints',{studentId:student,academicYearId:year,transactionId:automatic[0].id,requestId:'reject-auto-reverse',reason:'تصحيح'}));
  await assert.rejects(()=>run('saveAcademicRecords',payload));
  await run('savePointsRules',{pointsRules:[{mode:'attendance',status:'present',enabled:true,amount:999,minimumPercentage:0}]});
  await run('saveAcademicRecords',{...payload,rows:[{studentId:student,status:'absent',updatedAt:record.updatedAt}]});
  record=(await query.get()).docs[0].data();
  assert.equal(record.autoAmount,0);
  await run('saveAcademicRecords',{...payload,rows:[{studentId:student,status:'present',updatedAt:record.updatedAt}]});
  record=(await query.get()).docs[0].data();
  assert.equal(record.autoAmount,10);
  assert.equal((await db.collection('pointTransactions').where('sourceType','==','academicRule').get()).size,3);
});
test('achievement conditions require evidence, preserve awards, and do not duplicate',async()=>{
 const badge=(await run('saveRecord',{collection:'badges',data:{name:'بطل الاختبار',criteria:'متوسط ٨٠٪ مع اختبار واحد'}})).id;
 await run('saveAchievementRules',{achievementRules:[{badgeId:badge,metric:'examAverage',enabled:true,threshold:80,minimumRecords:2}]});
 assert.equal((await run('evaluateAchievements',{year})).count,0);
 await run('saveAchievementRules',{achievementRules:[{badgeId:badge,metric:'examAverage',enabled:true,threshold:80,minimumRecords:1}]});
 assert.equal((await run('evaluateAchievements',{year})).count,1);
 assert.equal((await run('evaluateAchievements',{year})).count,0);
 const earned=(await db.collection('studentBadges').get()).docs[0].data();
 assert.equal(earned.evidence.value,90);
 assert.equal(earned.criteriaSnapshot.minimumRecords,1);
 const report=await run('generateReport',{year,from:'2026-11-01',to:'2026-11-30'});
 assert.equal(report.monthlyEngagement[0].submitted,1);
 assert.equal(report.rankingChanges.length,1);
 assert.equal(report.groupPerformance[0].totalStudents,1);
 assert.equal(report.groupPerformance[0].examAverage,90);
});
test('large administrative recovery validates, locks writes and resumes without duplicates',async()=>{
 const {validateBackup}=require('../src/backup_validation');
 assert.throws(()=>validateBackup({version:1,data:{private:[{id:'owner',uid:'bad'}]}}));
 assert.throws(()=>validateBackup({version:1,data:{students:[{id:'same'},{id:'same'}]}}));
 const backup=await run('exportBackup',{});
 await db.doc('private/maintenance').set({active:true});
 await assert.rejects(()=>run('adjustPoints',{studentId:student,academicYearId:year,amount:1,reason:'test',requestId:'maintenance-reject'}));
 await db.doc('private/maintenance').set({active:false});
 const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
 const {promisify}=require('node:util');
 const execFile=promisify(require('node:child_process').execFile);
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'genuis-restore-')),file=path.join(dir,'backup.json');
 fs.writeFileSync(file,JSON.stringify(backup));
 try{
  await execFile(process.execPath,['scripts/backup-admin.js','check','demo-genuis',file]);
  await fetch('http://127.0.0.1:8080/emulator/v1/projects/demo-genuis/databases/(default)/documents',{method:'DELETE'});
  await execFile(process.execPath,['scripts/backup-admin.js','restore','demo-genuis',file,'--apply']);
  const count=(await db.collection('pointTransactions').get()).size;
  await execFile(process.execPath,['scripts/backup-admin.js','restore','demo-genuis',file,'--apply']);
  assert.equal((await db.collection('pointTransactions').get()).size,count);
  assert.equal((await db.doc('private/maintenance').get()).data().active,false);
 }finally{fs.rmSync(dir,{recursive:true,force:true});}
});
