'use strict';
const d=require('./domain');
function validate(value){
 d.requireValue(Array.isArray(value)&&value.length<=30,'عدد شروط الشارات غير صالح');
 const ids=new Set();return value.map(r=>{
  d.identifier(r.badgeId);d.requireValue(!ids.has(r.badgeId),'شارة مكررة');ids.add(r.badgeId);
  d.requireValue(['attendance','examAverage','homework','balance'].includes(r.metric)&&typeof r.enabled==='boolean'&&Number.isFinite(r.threshold)&&r.threshold>=0&&r.threshold<=(r.metric==='balance'?1000000:100)&&Number.isSafeInteger(r.minimumRecords)&&r.minimumRecords>=1&&r.minimumRecords<=1000,'شرط شارة غير صالح');
  return {badgeId:r.badgeId,metric:r.metric,enabled:r.enabled,threshold:r.threshold,minimumRecords:r.minimumRecords};
 });
}
function eligible(rule,student){
 const count={attendance:'attendanceCount',examAverage:'examCount',homework:'homeworkCount'}[rule.metric];
 return rule.enabled && student[rule.metric]!=null && student[rule.metric]>=rule.threshold && (!count||student[count]>=rule.minimumRecords);
}
module.exports={validate,eligible};
