'use strict';
const d=require('./domain');
const date=r=>r.date??d.cairoDate(r.createdAt);
function analytics(students,data,from,to) {
  const rankAt=(end,inclusive)=>d.rank(students.map(s=>({studentId:s.id,balance:data.pointTransactions.filter(r=>r.studentId===s.id&&(inclusive?date(r)<=end:date(r)<end)).reduce((n,r)=>n+r.amount,0)})));
  const before=rankAt(from,false),after=rankAt(to,true);
  const rankingChanges=after.map((r,i)=>({...r,name:students.find(s=>s.id===r.studentId).name,rank:i+1,previousRank:before.findIndex(s=>s.studentId===r.studentId)+1,change:before.findIndex(s=>s.studentId===r.studentId)-i}));
  const performance=students.map(s=>{
    const grades=data.examResults.filter(r=>r.studentId===s.id&&r.score!=null&&date(r)>=from&&date(r)<=to).sort((a,b)=>date(a).localeCompare(date(b))||a.id.localeCompare(b.id));
    return {studentId:s.id,name:s.name,examChange:grades.length<2?null:d.percentage(grades.at(-1).score,grades.at(-1).maxScore)-d.percentage(grades.at(-2).score,grades.at(-2).maxScore)};
  });
  const monthlyEngagement=d.reportMonths(from,to).map(month=>{
    const rows=c=>data[c].filter(r=>date(r).startsWith(month)&&date(r)>=from&&date(r)<=to);
    const grades=rows('examResults').filter(r=>r.score!=null);
    return {name:month,present:rows('attendanceRecords').filter(r=>['present','late'].includes(r.status)).length,submitted:rows('homeworkSubmissions').filter(r=>['submitted','late'].includes(r.status)).length,examAverage:grades.length?grades.reduce((n,r)=>n+d.percentage(r.score,r.maxScore),0)/grades.length:null,netPoints:rows('pointTransactions').reduce((n,r)=>n+r.amount,0)};
  });
  return {rankingChanges,performance,monthlyEngagement};
}
module.exports={analytics};
