#!/usr/bin/env node
'use strict';
// Administrative recovery for large backups. Uses Application Default Credentials, never app credentials.
const fs=require('node:fs');
const crypto=require('node:crypto');
const {initializeApp,applicationDefault}=require('firebase-admin/app');
const {getFirestore,FieldPath}=require('firebase-admin/firestore');
const {collections,validateBackup}=require('../src/backup_validation');
const {isDeepStrictEqual}=require('node:util');
(async()=>{
 const [mode,project,file,confirmation]=process.argv.slice(2);
 if(!['export','check','restore'].includes(mode)||!project||!file)throw Error('Usage: node scripts/backup-admin.js export|check|restore PROJECT FILE [--apply]');
 if(mode==='check'){
  const rows=validateBackup(JSON.parse(fs.readFileSync(file,'utf8')));
  console.log(JSON.stringify({valid:true,records:rows.length}));return;
 }
 initializeApp({projectId:project,credential:applicationDefault()});
 const db=getFirestore(),lock=db.doc('private/maintenance');
 if(mode==='export'){
  const data={};
  for(const collection of collections){
   data[collection]=[];let cursor;
   while(true){let q=db.collection(collection).orderBy(FieldPath.documentId()).limit(500);if(cursor)q=q.startAfter(cursor);
    const page=await q.get();data[collection].push(...page.docs.map(doc=>({id:doc.id,...doc.data()})));
    if(page.size<500)break;cursor=page.docs.at(-1).id;
   }
  }
  // Exclusive creation protects an existing backup from accidental replacement.
  fs.writeFileSync(file,JSON.stringify({version:1,generatedAt:new Date().toISOString(),data}),{flag:'wx',mode:0o600});
  console.log('Backup exported.');return;
 }
 const raw=fs.readFileSync(file,'utf8'),rows=validateBackup(JSON.parse(raw));
 if(confirmation!=='--apply') {console.log(JSON.stringify({dryRun:true,records:rows.length,instruction:'Use --apply only for an empty database or resuming this exact backup.'}));return;}
 const checksum=crypto.createHash('sha256').update(raw).digest('hex');
 await db.runTransaction(async tx=>{
  const current=await tx.get(lock);
  if(current.data()?.active&&current.data().checksum!==checksum)throw Error('A different maintenance operation is active.');
  tx.set(lock,{active:true,checksum,total:rows.length,startedAt:current.data()?.startedAt??new Date().toISOString()});
 });
 // No document is overwritten. Existing identical documents allow an interrupted restore to resume.
 const expected=new Map(rows.map(r=>[`${r.collection}/${r.id}`,r.data]));
 for(const collection of collections){
  let cursor;
  while(true){let q=db.collection(collection).orderBy(FieldPath.documentId()).limit(500);if(cursor)q=q.startAfter(cursor);
   const page=await q.get();
   for(const doc of page.docs){if(!expected.has(doc.ref.path)||!isDeepStrictEqual(expected.get(doc.ref.path),doc.data()))throw Error('Database is not empty or contains conflicting data. Maintenance remains active; inspect before resuming.');}
   if(page.size<500)break;cursor=page.docs.at(-1).id;
  }
 }
 for(let offset=0;offset<rows.length;offset+=200){
  const chunk=rows.slice(offset,offset+200),refs=chunk.map(r=>db.doc(`${r.collection}/${r.id}`));
  const docs=await db.getAll(...refs),batch=db.batch();
  chunk.forEach((r,i)=>{if(!docs[i].exists)batch.create(refs[i],r.data);else if(!isDeepStrictEqual(docs[i].data(),r.data))throw Error('Concurrent conflicting modification; restore stopped.');});
  await batch.commit();console.log(JSON.stringify({restored:Math.min(offset+200,rows.length),total:rows.length}));
 }
 await lock.set({active:false,checksum,total:rows.length,completedAt:new Date().toISOString()});
 console.log('Restore complete; application access restored.');
})().catch(e=>{console.error(e.message);process.exitCode=1;});
