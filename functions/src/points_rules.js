'use strict';
const d = require('./domain');
function validateRules(value) {
  d.requireValue(Array.isArray(value) && value.length <= 12, 'عدد قواعد النقاط غير صالح');
  const seen = new Set();
  return value.map(r => {
    const statuses = r.mode === 'homework' ? ['submitted','missing','late','excused'] : ['present','absent','late','excused'];
    d.requireValue(['attendance','exam','homework'].includes(r.mode) && statuses.includes(r.status), 'نوع قاعدة غير صالح');
    d.requireValue(typeof r.enabled === 'boolean' && Number.isSafeInteger(r.amount) && Math.abs(r.amount) <= 10000, 'قيمة قاعدة غير صالحة');
    d.requireValue(Number.isFinite(r.minimumPercentage) && r.minimumPercentage >= 0 && r.minimumPercentage <= 100, 'حد الدرجة غير صالح');
    const key = r.mode + ':' + r.status;
    d.requireValue(!seen.has(key), 'قاعدة مكررة'); seen.add(key);
    return {mode:r.mode,status:r.status,enabled:r.enabled,amount:r.amount,minimumPercentage:r.minimumPercentage};
  });
}
function ruleAmount(rules, mode, row) {
  const rule = rules.find(r => r.enabled && r.mode === mode && r.status === row.status);
  if (!rule) return 0;
  if (mode !== 'attendance' && rule.minimumPercentage > 0 &&
      (row.score == null || d.percentage(row.score,row.maxScore) < rule.minimumPercentage)) return 0;
  return rule.amount;
}
module.exports = { validateRules, ruleAmount };
