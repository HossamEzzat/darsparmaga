'use strict';
const d=require('./domain');
const collections=[...Object.keys(d.schemas),'attendanceRecords','examResults','homeworkSubmissions','pointTransactions','pointBalances','studentBadges','rewardRedemptions','activities','notifications','settings','studentCodes','reversals'];
function validateBackup(payload){
 d.requireValue(payload?.version===1&&payload.data&&typeof payload.data==='object'&&!Array.isArray(payload.data),'نسخة غير صالحة');
 const entries=[];
 for(const [collection,rows] of Object.entries(payload.data)){
  d.requireValue(collections.includes(collection)&&Array.isArray(rows),'مجموعة غير مسموحة');
  const seen=new Set();
  for(const row of rows){
   d.requireValue(row&&typeof row==='object'&&!Array.isArray(row),'سجل غير صالح');
   const {id,...data}=row;d.identifier(id);d.requireValue(!seen.has(id),'معرف مكرر في النسخة');seen.add(id);
   d.requireValue(Buffer.byteLength(JSON.stringify(data))<900000,'السجل أكبر من الحد المسموح');
   entries.push({collection,id,data});
  }
 }
 d.requireValue(entries.length>0&&entries.length<=100000,'تدعم الأداة من سجل واحد إلى ١٠٠ ألف سجل');
 return entries;
}
module.exports={collections,validateBackup};
