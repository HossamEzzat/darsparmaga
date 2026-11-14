"use strict";
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { defineString } = require("firebase-functions/params");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const crypto = require("node:crypto");
const d = require("./domain");
const rules = require("./points_rules");
const {analytics} = require("./analytics");
initializeApp();
const db = getFirestore();
const owner = defineString("OWNER_UID");
const options = {
  region: "europe-west1",
  maxInstances: 3,
  timeoutSeconds: 120,
};
const now = () => new Date().toISOString();
const hash = (...parts) =>
  crypto.createHash("sha256").update(JSON.stringify(parts)).digest("hex");
const audit = (tx, type, actor, details) =>
  tx.create(db.collection("activities").doc(), {
    type,
    actor,
    description: labels[type] ?? type,
    createdAt: now(),
    ...details,
  });
const labels = {
  saveRecord: "حفظ سجل",
  points: "تعديل نقاط",
  redeem: "استبدال مكافأة",
  academic: "تسجيل حضور أو تقييم",
  badge: "منح شارة",
  settings: "تعديل الإعدادات",
  activateYear: "تغيير العام الحالي",
  import: "استيراد طلاب",
  restore: "استعادة نسخة احتياطية",
};
function secured(handler) {
  return onCall(options, async (request) => {
    if (!request.auth || request.auth.uid !== owner.value())
      throw new HttpsError("permission-denied", "غير مصرح بالدخول");
    try {
      if((await db.doc('private/maintenance').get()).data()?.active)throw new HttpsError('unavailable','البيانات قيد الصيانة. أعد المحاولة بعد انتهاء الاستعادة.');
      return await handler(request.data ?? {}, request.auth.uid);
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      if (error.code === 6)
        throw new HttpsError("already-exists", "السجل موجود بالفعل");
      if (error.code === 10)
        throw new HttpsError("aborted", "حدث تعديل متزامن. أعد المحاولة.");
      if (error.message && !error.code)
        throw new HttpsError("failed-precondition", error.message);
      console.error("operation failed", error.code);
      throw new HttpsError("internal", "تعذر إتمام العملية");
    }
  });
}
async function existing(tx, collection, id) {
  const snapshot = await tx.get(
    db.collection(collection).doc(d.identifier(id)),
  );
  d.requireValue(snapshot.exists, "السجل المرتبط غير موجود");
  return snapshot.data();
}
async function references(tx, data) {
  if (data.academicYearId) {
    const y = await existing(tx, "academicYears", data.academicYearId);
    d.requireValue(y.status !== "archived", "العام الدراسي مؤرشف");
    if(data.startDate && data.endDate)d.requireValue(data.startDate>=y.startDate && data.endDate<=y.endDate,'الفصل يجب أن يقع داخل العام الدراسي');
  }
  if(data.termId){
    const term=await existing(tx,'terms',data.termId);
    d.requireValue(term.academicYearId===data.academicYearId&&term.status!=='archived','الفصل لا يتبع العام المحدد أو مؤرشف');
    const date=data.date??data.dueDate;
    if(date)d.requireValue(date>=term.startDate&&date<=term.endDate,'التاريخ خارج نطاق الفصل الدراسي');
  }
  if (data.groupId) {
    const g = await existing(tx, "groups", data.groupId);
    d.requireValue(
      g.academicYearId === data.academicYearId && g.status !== "archived",
      "المجموعة لا تتبع العام المحدد أو مؤرشفة",
    );
  }
  if (data.studentId) {
    const s = await existing(tx, "students", data.studentId);
    d.requireValue(s.status !== "archived", "الطالب مؤرشف");
  }
}
exports.saveRecord = secured(async ({ collection, id, data }, uid) => {
  const clean = d.validateRecord(collection, data);
  const targetId =
    collection === "enrollments"
      ? hash(clean.studentId, clean.academicYearId, clean.groupId)
      : id
        ? d.identifier(id)
        : db.collection(collection).doc().id;
  const ref = db.collection(collection).doc(targetId);
  await db.runTransaction(async (tx) => {
    const prev = await tx.get(ref);
    await references(tx, clean);
    if(collection==='terms' && prev.exists){
      for(const source of ['sessions','exams','homework']){
        const linked=await tx.get(db.collection(source).where('termId','==',targetId).limit(5001));
        d.requireValue(linked.size<=5000,'تعديل الفصل يحتاج مراجعة إدارية بسبب عدد السجلات');
        for(const document of linked.docs){const date=document.data().date??document.data().dueDate;d.requireValue(date>=clean.startDate&&date<=clean.endDate,'نطاق الفصل الجديد يستبعد سجلات دراسية مرتبطة');}
      }
    }

    if (prev.exists && data.updatedAt !== prev.data().updatedAt)
      throw new Error("تم تعديل السجل من نافذة أخرى. حدّث البيانات أولًا.");
    if (
      prev.exists &&
      ["enrollments", "groups", "sessions", "exams", "homework", "terms"].includes(
        collection,
      )
    )
      for (const key of ["academicYearId", "groupId", "studentId", "termId"])
        if (prev.data()[key])
          d.requireValue(
            prev.data()[key] === clean[key],
            "لا يمكن نقل سجل تاريخي بين الأعوام أو المجموعات. أنشئ سجلًا جديدًا.",
          );
    let codeRef, oldCodeRef;
    if (collection === "students") {
      codeRef = db.collection("studentCodes").doc(hash(clean.code));
      const code = await tx.get(codeRef);
      d.requireValue(
        !code.exists || code.data().studentId === targetId,
        "كود الطالب مستخدم بالفعل",
      );
      if (prev.exists && prev.data().code !== clean.code)
        oldCodeRef = db.collection("studentCodes").doc(hash(prev.data().code));
    }
    if (codeRef) tx.set(codeRef, { studentId: targetId });
    if (oldCodeRef) tx.delete(oldCodeRef);
    tx.set(ref, {
      ...clean,
      createdAt: prev.data()?.createdAt ?? now(),
      updatedAt: now(),
    });
    audit(tx, "saveRecord", uid, {
      collection,
      entityId: targetId,
      studentId:
        collection === "students" ? targetId : (clean.studentId ?? null),
      academicYearId: clean.academicYearId ?? null,
      groupId: clean.groupId ?? null,
      before: prev.data() ?? null,
      after: clean,
    });
  });
  return { id: targetId };
});
exports.activateYear = secured(async ({ id }, uid) =>
  db.runTransaction(async (tx) => {
    const year = await existing(tx, "academicYears", id);
    d.requireValue(year.status !== "archived", "العام مؤرشف");
    tx.set(db.doc("settings/general"), { currentYearId: id }, { merge: true });
    audit(tx, "activateYear", uid, { academicYearId: id });
  }),
);
exports.saveSettings = secured(async (data, uid) => {
  d.requireValue(
    typeof data.allowNegative === "boolean" &&
      Number.isFinite(data.attendanceThreshold) &&
      data.attendanceThreshold >= 0 &&
      data.attendanceThreshold <= 100,
    "إعدادات غير صالحة",
  );
  for(const [key,min,max] of [['absenceThreshold',1,1000],['homeworkThreshold',0,100],['declineThreshold',1,100]]) {
    if(data[key]!=null)d.requireValue(Number.isFinite(data[key])&&data[key]>=min&&data[key]<=max,'حد تنبيه غير صالح');
  }
  await db.runTransaction(async (tx) => {
    tx.set(
      db.doc("settings/general"),
      {
        allowNegative: data.allowNegative,
        attendanceThreshold: data.attendanceThreshold,
        absenceThreshold:data.absenceThreshold??3,homeworkThreshold:data.homeworkThreshold??100,declineThreshold:data.declineThreshold??10,
      },
      { merge: true },
    );
    audit(tx, "settings", uid, {});
  });
});
exports.savePointsRules = secured(async ({pointsRules}, uid) => {
  const clean = rules.validateRules(pointsRules);
  await db.runTransaction(async tx => {
    tx.set(db.doc('settings/general'), {pointsRules:clean}, {merge:true});
    audit(tx,'settings',uid,{pointsRules:clean});
  });
});
exports.saveAcademicRecords = secured(
  async ({ mode, sourceCollection, sourceId, rows }, uid) => {
    const expected = {
      attendance: "sessions",
      exam: "exams",
      homework: "homework",
    };
    d.requireValue(
      expected[mode] === sourceCollection &&
        Array.isArray(rows) &&
        rows.length > 0 &&
        rows.length <= 200,
      "سجل أو عدد طلاب غير صالح",
    );
    d.requireValue(
      new Set(rows.map((r) => r.studentId)).size === rows.length,
      "طالب مكرر",
    );
    const dest = {
      attendance: "attendanceRecords",
      exam: "examResults",
      homework: "homeworkSubmissions",
    }[mode];
    await db.runTransaction(async (tx) => {
      const source = await existing(tx, sourceCollection, sourceId);
      d.requireValue(source.status !== "archived", "السجل مؤرشف");
      await references(tx, source);
      const settings = (await tx.get(db.doc('settings/general'))).data() ?? {};
      const output = [];
      for (const row of rows) {
        d.identifier(row.studentId);
        await references(tx,{studentId:row.studentId});
        const membership = await tx.get(
          db.doc(
            `enrollments/${hash(row.studentId, source.academicYearId, source.groupId)}`,
          ),
        );
        d.requireValue(
          membership.exists && membership.data().status !== "archived",
          "الطالب غير مسجل في المجموعة",
        );
        const statuses =
          mode === "homework"
            ? ["submitted", "missing", "late", "excused"]
            : ["present", "absent", "late", "excused"];
        d.requireValue(statuses.includes(row.status), "حالة غير صالحة");
        if (mode !== "attendance" && row.score != null)
          d.percentage(row.score, source.maxScore);
        d.requireValue(
          typeof (row.notes ?? "") === "string" &&
            (row.notes ?? "").length <= 2000,
          "ملاحظات غير صالحة",
        );
        const ref = db.collection(dest).doc(hash(sourceId, row.studentId));
        const prior = await tx.get(ref);
        d.requireValue(
          !prior.exists || row.updatedAt === prior.data().updatedAt,
          "تم تعديل سجل الطالب من نافذة أخرى. أعد تحميله قبل الحفظ.",
        );
        const value = {
          studentId: row.studentId,
          sourceId,
          academicYearId: source.academicYearId,
          groupId: source.groupId,
          status: row.status,
          notes: row.notes ?? "",
          date: source.date ?? source.dueDate,
          createdAt: prior.data()?.createdAt ?? now(),
          updatedAt: now(),
        };
        if (mode !== "attendance") {
          value.score = row.score ?? null;
          value.maxScore = source.maxScore;
        }
        // Existing records retain their original rule snapshot; settings never rewrite history.
        const snapshot = prior.exists ? (prior.data().pointsRules ?? []) : (settings.pointsRules ?? []);
        value.pointsRules = snapshot;
        value.autoAmount = rules.ruleAmount(snapshot, mode, value);
        value.revision = (prior.data()?.revision ?? 0) + 1;
        const delta = value.autoAmount - (prior.data()?.autoAmount ?? 0);
        let automatic = null;
        if (delta !== 0) {
          const balanceRef = db.doc(`pointBalances/${hash(row.studentId, source.academicYearId)}`);
          const balance = (await tx.get(balanceRef)).data() ?? {balance:0,earned:0,deducted:0};
          const next = d.pointsBalance(balance.balance, delta, settings.allowNegative === true);
          automatic = {balanceRef, balance:{studentId:row.studentId, academicYearId:source.academicYearId,
            balance:next, earned:balance.earned+Math.max(0,delta), deducted:balance.deducted+Math.max(0,-delta),updatedAt:now()},
            ref:db.doc(`pointTransactions/${hash('automatic',dest,ref.id,value.revision)}`),
            record:{studentId:row.studentId,academicYearId:source.academicYearId,amount:delta,
              reason:prior.exists?'تصحيح نقاط القاعدة الدراسية':'تطبيق قاعدة نقاط دراسية',sourceType:'academicRule',
              sourceId:ref.id,sourceCollection:dest,createdAt:now(),createdBy:uid,
              correctionReference:prior.data()?.autoTransactionId ?? null, revision:value.revision}};
          value.autoTransactionId = automatic.ref.id;
        } else if (prior.data()?.autoTransactionId) value.autoTransactionId = prior.data().autoTransactionId;
        output.push({ ref, value, automatic, before: prior.data() ?? null });
      }
      d.requireValue(output.reduce((n,item)=>n+2+(item.automatic?2:0),0) <= 500,
        'دفعة النقاط الآلية كبيرة؛ احفظ مجموعات أصغر.');
      for (const item of output) {
        if(item.automatic){tx.create(item.automatic.ref,item.automatic.record);tx.set(item.automatic.balanceRef,item.automatic.balance);}
        tx.set(item.ref, item.value);
        audit(tx, "academic", uid, {
          studentId: item.value.studentId,
          academicYearId: source.academicYearId,
          groupId: source.groupId,
          collection: dest,
          entityId: item.ref.id,
          before: item.before,
          after: item.value,
        });
      }
    });
    return { count: rows.length };
  },
);
async function ledger(input, uid, kind) {
  const { studentId, academicYearId, requestId } = input;
  d.identifier(studentId);
  d.identifier(academicYearId);
  d.identifier(requestId);
  const fingerprint = hash(input, kind),
    txRef = db.collection("pointTransactions").doc(hash(requestId));
  return db.runTransaction(async (tx) => {
    const duplicate = await tx.get(txRef);
    if (duplicate.exists) {
      d.requireValue(
        duplicate.data().fingerprint === fingerprint,
        "مفتاح عملية مستخدم لطلب مختلف",
      );
      return { id: txRef.id };
    }
    await references(tx, { studentId, academicYearId });
    const settings = (await tx.get(db.doc("settings/general"))).data() ?? {};
    const balanceRef = db.doc(
        `pointBalances/${hash(studentId, academicYearId)}`,
      ),
      prior = await tx.get(balanceRef),
      balance = prior.data() ?? { balance: 0, earned: 0, deducted: 0 };
    let amount = input.amount,
      reason = input.reason,
      reversal = null,
      reward = null;
    if (kind === "reverse") {
      const original = await tx.get(
        db
          .collection("pointTransactions")
          .doc(d.identifier(input.transactionId)),
      );
      d.requireValue(original.exists, "المعاملة الأصلية غير موجودة");
      reversal = original.id;
      const value = original.data();
      d.requireValue(
        value.studentId === studentId &&
          value.academicYearId === academicYearId &&
          !value.reversalReference &&
          value.sourceType !== "reward" && value.sourceType !== "academicRule",
        "لا يمكن عكس هذه المعاملة",
      );
      const reversed = await tx.get(db.doc(`reversals/${original.id}`));
      d.requireValue(!reversed.exists, "تم عكس المعاملة بالفعل");
      amount = -value.amount;
    }
    if (kind === "redeem") {
      reward = await existing(tx, "rewards", input.rewardId);
      d.requireValue(
        reward.status === "active" &&
          Number.isSafeInteger(reward.cost) &&
          reward.cost > 0,
        "المكافأة غير متاحة أو تكلفتها غير صالحة",
      );
      amount = -reward.cost;
      reason = `استبدال: ${reward.name}`;
    }
    d.requireValue(
      typeof reason === "string" &&
        reason.trim().length > 0 &&
        reason.length <= 1000,
      "سبب العملية مطلوب",
    );
    const next = d.pointsBalance(
      balance.balance,
      amount,
      kind === "redeem" ? false : settings.allowNegative === true,
    );
    const record = {
      studentId,
      academicYearId,
      amount,
      reason: reason.trim(),
      sourceType:
        kind === "redeem"
          ? "reward"
          : kind === "reverse"
            ? "reversal"
            : "manual",
      sourceId: input.rewardId ?? input.transactionId ?? null,
      createdAt: now(),
      createdBy: uid,
      reversalReference: reversal,
      fingerprint,
    };
    tx.create(txRef, record);
    tx.set(balanceRef, {
      studentId,
      academicYearId,
      balance: next,
      earned: balance.earned + Math.max(0, amount),
      deducted: balance.deducted + Math.max(0, -amount),
      updatedAt: now(),
    });
    if (reversal)
      tx.create(db.doc(`reversals/${reversal}`), { transactionId: txRef.id });
    if (reward)
      tx.create(db.collection("rewardRedemptions").doc(txRef.id), {
        studentId,
        academicYearId,
        rewardId: input.rewardId,
        cost: reward.cost,
        createdAt: now(),
      });
    audit(tx, kind === "redeem" ? "redeem" : "points", uid, {
      studentId,
      academicYearId,
      entityId: txRef.id,
      amount,
      reason,
    });
    return { id: txRef.id, balance: next };
  });
}
exports.adjustPoints = secured((data, uid) => ledger(data, uid, "manual"));
exports.reversePoints = secured((data, uid) => ledger(data, uid, "reverse"));
exports.redeemReward = secured((data, uid) => ledger(data, uid, "redeem"));
exports.awardBadge = secured(
  async ({ studentId, academicYearId, badgeId }, uid) =>
    db.runTransaction(async (tx) => {
      await references(tx, { studentId, academicYearId });
      const badge = await existing(tx, "badges", badgeId);
      d.requireValue(badge.status === "active", "الشارة مؤرشفة");
      const ref = db.doc(
        `studentBadges/${hash(studentId, academicYearId, badgeId)}`,
      );
      const previous = await tx.get(ref);
      d.requireValue(!previous.exists, "الطالب حصل على هذه الشارة بالفعل");
      tx.create(ref, {
        studentId,
        academicYearId,
        badgeId,
        name: badge.name,
        createdAt: now(),
      });
      audit(tx, "badge", uid, { studentId, academicYearId, badgeId });
    }),
);
async function all(collection, year, group) {
  let q = db.collection(collection);
  if (year) q = q.where("academicYearId", "==", year);
  if (group) q = q.where("groupId", "==", group);
  const snap = await q.limit(5001).get();
  d.requireValue(
    snap.size <= 5000,
    "حجم البيانات يتطلب تصديرًا مجزأً من الخادم. ضيّق نطاق التقرير.",
  );
  return snap.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
}
async function buildReport({ year, from, to, group }) {
  d.identifier(year);
  if (group) d.identifier(group);
  d.requireValue(
    /^\d{4}-\d{2}-\d{2}$/.test(from) &&
      /^\d{4}-\d{2}-\d{2}$/.test(to) &&
      from <= to,
    "نطاق تاريخ غير صالح",
  );
  const collections = [
    "enrollments",
    "attendanceRecords",
    "examResults",
    "homeworkSubmissions",
    "pointTransactions",
    "pointBalances",
    "studentBadges",
    "sessions",
    "exams",
    "homework",
  ];
  const fetched = await Promise.all(
    collections.map((c) =>
      all(
        c,
        year,
        ["pointBalances", "pointTransactions", "studentBadges"].includes(c) ? null : group,
      ),
    ),
  );
  const data = Object.fromEntries(collections.map((c, i) => [c, fetched[i]]));
  const ids = new Set(data.enrollments.map((r) => r.studentId));
  const history = {...data,pointTransactions:data.pointTransactions.filter(r=>ids.has(r.studentId))};
  const allAttendance = [...data.attendanceRecords];
  const monthKeys = d.reportMonths(from, to);
  const inRange = (r) => {
    const date = r.date ?? (r.createdAt ? d.cairoDate(r.createdAt) : "");
    return date >= from && date <= to;
  };
  for (const c of [
    "attendanceRecords",
    "examResults",
    "homeworkSubmissions",
    "pointTransactions",
  ])
    data[c] = data[c].filter(
      (r) => inRange(r) && (!group || ids.has(r.studentId)),
    );
  data.pointBalances = data.pointBalances.filter(
    (r) => !group || ids.has(r.studentId),
  );
  const students = (await all("students")).filter((s) => ids.has(s.id));
  const ranked = d
    .rank(students.map(s=>({studentId:s.id,balance:data.pointBalances.find(r=>r.studentId===s.id)?.balance??0,badges:data.studentBadges.filter(r=>r.studentId===s.id).map(r=>r.name)})))
    .map((r, i) => ({
      ...r,
      rank: i + 1,
      name: students.find((s) => s.id === r.studentId)?.name ?? "طالب",
      code: students.find((s) => s.id === r.studentId)?.code ?? "",
    }));
  const studentRows = students.map((s) => {
    const attendance = data.attendanceRecords.filter(
        (r) => r.studentId === s.id,
      ),
      grades = data.examResults.filter(
        (r) => r.studentId === s.id && r.score != null,
      ),
      hw = data.homeworkSubmissions.filter((r) => r.studentId === s.id),
      points = data.pointTransactions.filter((r) => r.studentId === s.id);
    return {
      studentId: s.id,
      name: s.name,
      code: s.code,
      status: s.status,
      attendanceCount: attendance.filter(r=>r.status!=="excused").length,
      examCount:grades.length,
      homeworkCount:hw.length,
      attendance: d.attendanceRate(attendance),
      present: attendance.filter(r=>r.status==="present").length,
      excused: attendance.filter(r=>r.status==="excused").length,
      absent: attendance.filter((r) => r.status === "absent").length,
      late: attendance.filter((r) => r.status === "late").length,
      examAverage: grades.length
        ? grades.reduce((n, r) => n + d.percentage(r.score, r.maxScore), 0) /
          grades.length
        : null,
      homework: hw.length
        ? (100 *
            hw.filter((r) => ["submitted", "late"].includes(r.status)).length) /
          hw.length
        : null,
      earned: points.reduce((n, r) => n + Math.max(0, r.amount), 0),
      deducted: points.reduce((n, r) => n + Math.max(0, -r.amount), 0),
      balance:
        data.pointBalances.find((r) => r.studentId === s.id)?.balance ?? 0,
    };
  });
  const settings = (await db.doc("settings/general").get()).data() ?? {};
  const today = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Africa/Cairo",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(new Date());
  const groups = await all("groups", year);
  const groupPerformance = groups
    .filter((g) => !group || g.id === group)
    .map((g) => ({
      id:g.id,
      name: g.name,
      attendance: d.attendanceRate(
        data.attendanceRecords.filter((r) => r.groupId === g.id),
      ),
    }));
  const examTrends = data.exams
    .filter(inRange)
    .sort((a, b) => a.date.localeCompare(b.date))
    .map((e) => {
      const grades = data.examResults.filter(
        (r) => r.sourceId === e.id && r.score != null,
      );
      return {
        name: e.title,
        date: e.date,
        highest:grades.length?Math.max(...grades.map(r=>d.percentage(r.score,r.maxScore))):null,
        lowest:grades.length?Math.min(...grades.map(r=>d.percentage(r.score,r.maxScore))):null,
        average: grades.length
          ? grades.reduce((n, r) => n + d.percentage(r.score, r.maxScore), 0) /
            grades.length
          : null,
      };
    });
  for(const g of groupPerformance){
    const groupRecord=groups.find(r=>r.id===g.id);
    const memberIds=new Set(data.enrollments.filter(r=>r.groupId===groupRecord.id).map(r=>r.studentId));
    const members=studentRows.filter(r=>memberIds.has(r.studentId));
    const average=key=>{const values=members.filter(r=>r[key]!=null);return values.length?values.reduce((n,r)=>n+r[key],0)/values.length:null;};
    g.totalStudents=members.length;g.examAverage=average('examAverage');g.homework=average('homework');g.totalPoints=members.reduce((n,r)=>n+r.balance,0);
  }
  const periodLeaderboard = d
    .rank(
      studentRows.map((r) => ({
        studentId: r.studentId,
        name: r.name,
        code: r.code,
        balance: r.earned - r.deducted,
        badges:data.studentBadges.filter(b=>b.studentId===r.studentId).map(b=>b.name),
      })),
    )
    .map((r, i) => ({ ...r, rank: i + 1 }));
  return {
    ...analytics(students,history,from,to),
    yearName:(await db.doc(`academicYears/${year}`).get()).data()?.name??year,
    year,
    today,
    totalGroups: groups.filter((g) => !group || g.id === group).length,
    archivedStudents: students.filter((s) => s.status === "archived").length,
    todaySessions: data.sessions.filter(
      (s) => s.date === today && s.status === "active",
    ).length,
    todayPresent: allAttendance.filter(
      (r) => r.date === today && ["present", "late"].includes(r.status),
    ).length,
    todayAbsent: allAttendance.filter(
      (r) => r.date === today && r.status === "absent",
    ).length,
    pointsDistribution:{positive:studentRows.filter(s=>s.balance>0).length,zero:studentRows.filter(s=>s.balance===0).length,negative:studentRows.filter(s=>s.balance<0).length},
    groupPerformance,
    examTrends,
    periodLeaderboard,
    homeworkDeadlines: data.homework
      .filter((r) => r.status === "active" && r.dueDate >= today)
      .sort((a, b) => a.dueDate.localeCompare(b.dueDate))
      .slice(0, 6),
    from,
    to,
    generatedAt: now(),
    students: studentRows,
    totalStudents: students.length,
    activeStudents: students.filter((s) => s.status === "active").length,
    attendance: d.attendanceRate(data.attendanceRecords),
    earned: studentRows.reduce((n, r) => n + r.earned, 0),
    deducted: studentRows.reduce((n, r) => n + r.deducted, 0),
    leaderboard: ranked,
    attention: studentRows.filter(
      (r) =>
        r.attendance != null &&
        r.attendance < (settings.attendanceThreshold ?? 75),
    ),
    monthly: monthKeys.map((key) => {
      return {
        month: key,
        attendance: d.attendanceRate(
          data.attendanceRecords.filter((r) => r.date?.startsWith(key)),
        ),
      };
    }),
    upcomingSessions: data.sessions
      .filter((r) => r.status === "active" && r.date >= today)
      .sort((a, b) => a.date.localeCompare(b.date))
      .slice(0, 6),
    upcomingExams: data.exams
      .filter((r) => r.status === "active" && r.date >= today)
      .sort((a, b) => a.date.localeCompare(b.date))
      .slice(0, 6),
  };
}
exports.generateReport = secured(buildReport);

exports.searchRecords = secured(async ({ query }) => {
  d.requireValue(
    typeof query === "string" && query.trim().length >= 2 && query.length <= 80,
    "اكتب حرفين على الأقل",
  );
  query = query.trim();
  const results = await Promise.all(
    [
      ["students", "name"],
      ["students", "code"],
      ["groups", "name"],
    ].map(async ([c, field]) => {
      const snap = await db
        .collection(c)
        .where(field, ">=", query)
        .where(field, "<=", query + "\uf8ff")
        .limit(20)
        .get();
      return snap.docs.map((r) => ({
        id: r.id,
        collection: c,
        name: r.data().name,
        code: r.data().code ?? "",
      }));
    }),
  );
  return {
    results: [
      ...new Map(results.flat().map((r) => [r.collection + r.id, r])).values(),
    ],
  };
});
exports.importStudents = secured(async ({ rows }, uid) => {
  d.requireValue(
    Array.isArray(rows) && rows.length > 0 && rows.length <= 100,
    "يسمح باستيراد ١٠٠ طالب في كل دفعة",
  );
  const clean = rows.map((r) => d.validateRecord("students", r));
  d.requireValue(
    new Set(clean.map((r) => r.code)).size === clean.length,
    "أكواد مكررة في الملف",
  );
  await db.runTransaction(async (tx) => {
    for (const row of clean) {
      const code = await tx.get(db.doc(`studentCodes/${hash(row.code)}`));
      d.requireValue(!code.exists, `الكود ${row.code} موجود بالفعل`);
    }
    for (const row of clean) {
      const ref = db.collection("students").doc();
      tx.create(ref, { ...row, createdAt: now(), updatedAt: now() });
      tx.create(db.doc(`studentCodes/${hash(row.code)}`), {
        studentId: ref.id,
      });
    }
    audit(tx, "import", uid, { count: clean.length });
  });
  return { count: clean.length };
});
const backupCollections = [
  ...Object.keys(d.schemas),
  "attendanceRecords",
  "examResults",
  "homeworkSubmissions",
  "pointTransactions",
  "pointBalances",
  "studentBadges",
  "rewardRedemptions",
  "activities",
  "notifications",
  "settings",
  "studentCodes",
  "reversals",
];
exports.exportBackup = secured(async () => {
  const data = {};
  for (const c of backupCollections) data[c] = await all(c);
  return { version: 1, generatedAt: now(), data };
});
exports.restoreBackup = secured(async (payload, uid) => {
  d.requireValue(
    payload.version === 1 && payload.data && typeof payload.data === "object",
    "نسخة احتياطية غير صالحة",
  );
  const entries = Object.entries(payload.data);
  d.requireValue(
    entries.every(([c]) => backupCollections.includes(c)),
    "مجموعة غير مسموحة",
  );
  const total = entries.reduce(
    (n, [, rows]) => n + (Array.isArray(rows) ? rows.length : 10000),
    0,
  );
  d.requireValue(
    total > 0 && total <= 400,
    "الاستعادة المباشرة تدعم ٤٠٠ سجل. للنسخ الأكبر استخدم الاستعادة الإدارية الموثقة.",
  );
  // Restore is intentionally limited to an empty database; no newer record can be overwritten.
  await db.runTransaction(async (tx) => {
    for (const c of backupCollections) {
      const existing = await tx.get(db.collection(c).limit(1));
      d.requireValue(
        existing.empty,
        "الاستعادة تتطلب قاعدة بيانات فارغة لحماية السجلات الحالية",
      );
    }
    for (const [collection, rows] of entries)
      for (const row of rows) {
        const { id, ...data } = row;
        d.identifier(id);
        d.requireValue(data && typeof data === "object", "سجل غير صالح");
        tx.create(db.collection(collection).doc(id), data);
      }
    audit(tx, "restore", uid, { count: total });
  });
  return { count: total };
});
exports.markNotificationRead = secured(async ({ id }) => {
  d.identifier(id);
  await db.collection("notifications").doc(id).update({ read: true });
  return { ok: true };
});

async function refreshNotifications() {
  if((await db.doc('private/maintenance').get()).data()?.active)return {count:0};
  const settings = (await db.doc("settings/general").get()).data() ?? {};
  if (!settings.currentYearId) return { count: 0 };
  const today = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Africa/Cairo",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(new Date());
  const start = new Date();
  start.setUTCDate(start.getUTCDate() - 30);
  const report = await buildReport({
    year: settings.currentYearId,
    from: start.toISOString().slice(0, 10),
    to: today,
  });
  await evaluateAchievements({year:settings.currentYearId});
  const rewards=(await all('rewards')).filter(r=>r.status==='active');
  const candidates = [];
  for(const performance of report.performance){
    if(performance.examChange!=null && performance.examChange <= -(settings.declineThreshold??10)) candidates.push({id:hash('decline',performance.studentId,today),studentId:performance.studentId,description:`تراجع آخر اختبارين: ${performance.name} (${performance.examChange.toFixed(1)} نقطة مئوية)`,category:'performance'});
  }
  for (const student of report.students) {
    const eligible = rewards.filter(r=>r.cost<=student.balance);
    if(eligible.length)candidates.push({id:hash('eligible',student.studentId,today),studentId:student.studentId,description:`مكافآت متاحة: ${student.name} (${eligible.length})`,category:'reward'});
  }
  for (const student of report.attention)
    candidates.push({
      id: hash("attendance", student.studentId, today),
      studentId: student.studentId,
      description: `انخفاض حضور ${student.name} إلى ${student.attendance.toFixed(1)}٪`,
      category: "attendance",
    });
  for (const student of report.students) {
    if (student.absent >= (settings.absenceThreshold ?? 3))
      candidates.push({
        id: hash("absences", student.studentId, today),
        studentId: student.studentId,
        description: `غياب متكرر: ${student.name} (${student.absent})`,
        category: "attendance",
      });
    if (student.homework != null && student.homework < (settings.homeworkThreshold ?? 100))
      candidates.push({
        id: hash("homework", student.studentId, today),
        studentId: student.studentId,
        description: `متابعة الواجبات: ${student.name}`,
        category: "homework",
      });
  }
  for (const event of [...report.upcomingSessions, ...report.upcomingExams])
    candidates.push({
      id: hash("event", event.id, today),
      description: `موعد قادم: ${event.title} • ${event.date}`,
      category: "upcoming",
    });
  for (let offset = 0; offset < candidates.length; offset += 200) {
    await db.runTransaction(async (tx) => {
      const chunk = candidates.slice(offset, offset + 200);
      const existing = await Promise.all(
        chunk.map((r) => tx.get(db.doc(`notifications/${r.id}`))),
      );
      chunk.forEach((row, i) => {
        if (!existing[i].exists) {
          const { id, ...data } = row;
          tx.create(db.doc(`notifications/${id}`), {
            ...data,
            academicYearId: settings.currentYearId,
            createdAt: now(),
            read: false,
          });
        }
      });
    });
  }
  return { count: candidates.length };
}
exports.refreshNotifications = secured(refreshNotifications);
exports.dailyNotifications = onSchedule(
  {
    schedule: "0 7 * * *",
    timeZone: "Africa/Cairo",
    region: "europe-west1",
    maxInstances: 1,
  },
  refreshNotifications,
);

exports.calendarSessions = secured(async ({ year, date, group }) => {
  d.identifier(year);
  if (group) d.identifier(group);
  d.requireValue(/^\d{4}-\d{2}-\d{2}$/.test(date), "تاريخ غير صالح");
  let query = db
    .collection("sessions")
    .where("academicYearId", "==", year)
    .where("date", "==", date);
  if (group) query = query.where("groupId", "==", group);
  const result = await query.limit(201).get();
  d.requireValue(result.size <= 200, "ضيّق البحث باختيار مجموعة");
  return {
    rows: result.docs
      .map((r) => ({ id: r.id, ...r.data() }))
      .filter((r) => r.status === "active")
      .sort((a, b) => a.startTime.localeCompare(b.startTime)),
  };
});

const achievements = require('./achievement_rules');
exports.saveAchievementRules = secured(async ({achievementRules},uid)=>{
 const clean=achievements.validate(achievementRules);
 await db.runTransaction(async tx=>{
  for(const rule of clean) await existing(tx,'badges',rule.badgeId);
  tx.set(db.doc('settings/general'),{achievementRules:clean},{merge:true});
  audit(tx,'settings',uid,{achievementRules:clean});
 });
});
async function evaluateAchievements({year},uid='system'){
 d.identifier(year);
 const yearDoc=(await db.doc(`academicYears/${year}`).get()).data();
 d.requireValue(yearDoc&&yearDoc.status!=='archived','العام غير متاح');
 const settings=(await db.doc('settings/general').get()).data()??{};
 const configured=achievements.validate(settings.achievementRules??[]).filter(r=>r.enabled);
 if(!configured.length)return {count:0};
 const report=await buildReport({year,from:yearDoc.startDate,to:yearDoc.endDate});
 let count=0;
 for(const student of report.students.filter(s=>s.status==='active')){
  const candidates=configured.filter(r=>achievements.eligible(r,student));
  if(!candidates.length)continue;
  count+=await db.runTransaction(async tx=>{
   // Report is a dated evidence snapshot; awards remain historical even if a grade is later corrected.
   await references(tx,{studentId:student.studentId,academicYearId:year});
   const current=(await tx.get(db.doc('settings/general'))).data()??{};
   const rows=[];
   for(const rule of candidates){
    if(!current.achievementRules?.some(r=>JSON.stringify(r)===JSON.stringify(rule)))continue;
    const badge=await existing(tx,'badges',rule.badgeId);
    const id=hash(student.studentId,year,rule.badgeId),ref=db.doc(`studentBadges/${id}`);
    const prior=await tx.get(ref);
    if(badge.status==='active'&&!prior.exists) rows.push({ref,id,badge,rule});
   }
   for(const {ref,id,badge,rule} of rows){
    const evidence={metric:rule.metric,value:student[rule.metric],generatedAt:report.generatedAt};
    tx.create(ref,{studentId:student.studentId,academicYearId:year,badgeId:rule.badgeId,name:badge.name,createdAt:now(),criteriaSnapshot:rule,evidence});
    tx.create(db.doc(`notifications/${hash('achievement',id)}`),{studentId:student.studentId,academicYearId:year,category:'achievement',description:`إنجاز جديد: ${student.name} • ${badge.name}`,createdAt:now(),read:false});
    audit(tx,'badge',uid,{studentId:student.studentId,academicYearId:year,badgeId:rule.badgeId,evidence});
   }
   return rows.length;
  });
 }
 return {count};
}
exports.evaluateAchievements = secured(evaluateAchievements);
