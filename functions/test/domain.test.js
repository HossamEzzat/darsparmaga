const { test } = require("node:test");
const assert = require("node:assert/strict");
const d = require("../src/domain");
test("points preserve signs and disallow insufficient balance", () => {
  assert.equal(d.pointsBalance(10, 5), 15);
  assert.equal(d.pointsBalance(10, -5), 5);
  assert.throws(() => d.pointsBalance(10, -11));
  assert.equal(d.pointsBalance(10, -11, true), -1);
  for (const amount of [0, NaN, Infinity, 1.5])
    assert.throws(() => d.pointsBalance(0, amount));
});
test("grades validate range", () => {
  assert.equal(d.percentage(8, 10), 80);
  assert.throws(() => d.percentage(11, 10));
  assert.throws(() => d.percentage(1, 0));
});
test("attendance denominator excludes excused", () => {
  assert.equal(
    d.attendanceRate([{ status: "present" }, { status: "excused" }]),
    100,
  );
  assert.equal(d.attendanceRate([{ status: "excused" }]), null);
});
test("ranking ties are deterministic", () =>
  assert.deepEqual(
    d
      .rank([
        { studentId: "b", balance: 10 },
        { studentId: "a", balance: 10 },
      ])
      .map((r) => r.studentId),
    ["a", "b"],
  ));
test("student records reject malformed and strip unknown fields", () => {
  const row = d.validateRecord("students", {
    name: " أحمد ",
    code: "01",
    enrollmentDate: "2026-11-07",
    balance: 100,
  });
  assert.equal(row.name, "أحمد");
  assert.equal(row.balance, undefined);
  assert.throws(() => d.validateRecord("students", { name: "", code: "01" }));
});
test("session chronology and foreign identifiers validated", () => {
  assert.throws(() =>
    d.validateRecord("sessions", {
      title: "درس",
      academicYearId: "y",
      groupId: "g",
      date: "2026-11-07",
      startTime: "13:00",
      endTime: "12:00",
    }),
  );
  assert.throws(() => d.identifier("../secret"));
});

test("monthly report spans calendar years", () =>
  assert.deepEqual(d.reportMonths("2026-11-01", "2027-02-01"), [
    "2026-11",
    "2026-12",
    "2027-01",
    "2027-02",
  ]));
