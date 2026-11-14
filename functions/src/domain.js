"use strict";
const schemas = {
  students: [
    "name",
    "code",
    "phone?",
    "guardianPhone?",
    "enrollmentDate",
    "notes?",
  ],
  academicYears: ["name", "startDate", "endDate"],
  terms:["name","academicYearId","startDate","endDate"],
  groups: ["name", "academicYearId", "schedule", "description?"],
  enrollments: ["studentId", "academicYearId", "groupId"],
  sessions: [
    "title",
    "termId?",
    "academicYearId",
    "groupId",
    "date",
    "startTime",
    "endTime",
    "description?",
  ],
  exams: [
    "title",
    "termId?",
    "academicYearId",
    "groupId",
    "date",
    "maxScore",
    "description?",
  ],
  homework: [
    "title",
    "termId?",
    "academicYearId",
    "groupId",
    "dueDate",
    "maxScore",
    "description?",
  ],
  badges: ["name", "criteria", "description?"],
  rewards: ["name", "cost", "description?"],
};
function requireValue(condition, message) {
  if (!condition) throw new Error(message);
}
function identifier(value) {
  requireValue(
    typeof value === "string" && /^[a-zA-Z0-9_-]{1,150}$/.test(value),
    "معرف غير صالح",
  );
  return value;
}
function validateRecord(collection, input) {
  const schema = schemas[collection];
  requireValue(schema, "نوع سجل غير مدعوم");
  requireValue(
    input && typeof input === "object" && !Array.isArray(input),
    "بيانات غير صالحة",
  );
  const result = {};
  for (const spec of schema) {
    const key = spec.replace("?", ""),
      optional = spec.endsWith("?"),
      v = input[key];
    if (key === "maxScore" || key === "cost") {
      requireValue(
        Number.isFinite(v) &&
          Number.isSafeInteger(v * 100) &&
          v >= (key === "cost" ? 0 : 0.01) &&
          v <= 1000000,
        "قيمة رقمية غير صالحة",
      );
      if (key === "cost")
        requireValue(
          Number.isSafeInteger(v) && v > 0,
          "تكلفة المكافأة عدد صحيح موجب",
        );
      result[key] = v;
      continue;
    }
    requireValue(
      optional
        ? v == null || typeof v === "string"
        : typeof v === "string" && v.trim().length > 0,
      "أكمل الحقول المطلوبة",
    );
    const text = (v ?? "").trim();
    requireValue(text.length <= 2000, "النص أطول من المسموح");
    if (key.endsWith("Id") && text) identifier(text);
    if (key.endsWith("Date") || key === "date")
      requireValue(
        /^\d{4}-\d{2}-\d{2}$/.test(text) &&
          Number.isFinite(Date.parse(text)) &&
          new Date(text).toISOString().slice(0, 10) === text,
        "تاريخ غير صالح",
      );
    if (key.endsWith("Time"))
      requireValue(/^([01]\d|2[0-3]):[0-5]\d$/.test(text), "وقت غير صالح");
    if (key === "phone" || key === "guardianPhone")
      requireValue(
        !text || /^\+?[0-9 ()-]{7,20}$/.test(text),
        "رقم هاتف غير صالح",
      );
    result[key] = text;
  }
  if (["academicYears","terms"].includes(collection))
    requireValue(
      result.startDate < result.endDate,
      "نهاية العام يجب أن تلي بدايته",
    );
  if (collection === "sessions")
    requireValue(
      result.startTime < result.endTime,
      "وقت النهاية يجب أن يلي البداية",
    );
  result.status = input.status === "archived" ? "archived" : "active";
  return result;
}
function pointsBalance(balance, amount, allowNegative = false) {
  requireValue(
    Number.isSafeInteger(amount) && amount !== 0 && Math.abs(amount) <= 1000000,
    "النقاط يجب أن تكون عددًا صحيحًا غير صفري",
  );
  requireValue(Number.isSafeInteger(balance), "رصيد غير صالح");
  const result = balance + amount;
  requireValue(Number.isSafeInteger(result), "الرصيد تجاوز الحد");
  requireValue(allowNegative || result >= 0, "رصيد النقاط غير كافٍ");
  return result;
}
function percentage(score, maximum) {
  requireValue(
    Number.isFinite(score) && maximum > 0 && score >= 0 && score <= maximum,
    "الدرجة خارج النطاق",
  );
  return (score / maximum) * 100;
}
function attendanceRate(rows) {
  const counted = rows.filter((r) => r.status !== "excused");
  return counted.length
    ? (100 *
        counted.filter((r) => ["present", "late"].includes(r.status)).length) /
        counted.length
    : null;
}
function rank(rows) {
  return [...rows].sort(
    (a, b) => b.balance - a.balance || a.studentId.localeCompare(b.studentId),
  );
}
module.exports = {
  schemas,
  requireValue,
  identifier,
  validateRecord,
  pointsBalance,
  percentage,
  attendanceRate,
  rank,
};

function cairoDate(instant) {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Africa/Cairo",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(new Date(instant));
}
function reportMonths(from, to) {
  const cursor = new Date(from.slice(0, 7) + "-01T00:00:00Z");
  const result = [];
  while (cursor.toISOString().slice(0, 7) <= to.slice(0, 7)) {
    result.push(cursor.toISOString().slice(0, 7));
    requireValue(result.length <= 60, "اختر نطاقًا لا يزيد عن خمس سنوات");
    cursor.setUTCMonth(cursor.getUTCMonth() + 1);
  }
  return result;
}
module.exports.cairoDate = cairoDate;
module.exports.reportMonths = reportMonths;
