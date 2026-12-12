import {randomBytes} from 'node:crypto';
import {readFileSync} from 'node:fs';

const targetCounts=Object.freeze({paw:1,mud:6,tangles:3,leaves:3,sap:2});
const ID=/^[a-f0-9]{24}$/;
const id=s=>typeof s==='string'&&ID.test(s);
const atRug=(p,now)=>p.zone==='vet'&&p.grounded&&now>=p.updated&&now-p.updated<=1800
 &&Math.abs(p.y-.045)<=.65&&Math.hypot(p.x-3,p.z-1.1)<=2.2;

export function createVetProgress(store){
 const visits=new WeakMap();
 function apply(peer,m,now){
  const p=peer.profile;
  const fields={start:['request','caseId'],stroke:['visit','step'],finish:['visit'],end:['visit']};
  if(!p||!Object.hasOwn(fields,m.operation)||Object.keys(m).some(k=>!['type','action','operation',...fields[m.operation]].includes(k))
   ||!id(m.operation==='start'?m.request:m.visit))return {error:'Invalid clinic request.'};
  const receipts=Array.isArray(p.vetVisitReceipts)?p.vetVisitReceipts:[];
  if(m.operation==='finish'){
   const previous=receipts.find(r=>r?.visit===m.visit);
   if(previous)return {visit:m.visit,step:previous.step,earned:previous.earned,complete:true};
  }
  let run=visits.get(peer);
  if(m.operation==='end'){
   if(run?.visit===m.visit)visits.delete(peer);
   return {silent:true};
  }
  const retryFinish=m.operation==='finish'&&run?.visit===m.visit&&run.retry;
  if(!atRug(peer,now)&&!retryFinish)return {error:'Stand by the puppy rug.',retry:true};
  if(m.operation==='start'){
   if(typeof m.caseId!=='string'||!Object.hasOwn(targetCounts,m.caseId))return {error:'Unknown clinic case.'};
   if(run?.request===m.request&&run.caseId!==m.caseId)return {error:'Finish the selected clinic case.'};
   if(run?.request!==m.request){
    if(run&&now-run.beganAt<1000)return {error:'The next puppy is on its way.',retry:true};
    run={request:m.request,caseId:m.caseId,required:targetCounts[m.caseId],visit:randomBytes(12).toString('hex'),beganAt:now,lastAt:now,step:0,done:false,retry:false};
    visits.set(peer,run);
   }
   return {request:run.request,visit:run.visit,step:run.step};
  }
  if(!run||run.visit!==m.visit)return {error:'Start another clinic visit.'};
  if(m.operation==='stroke'){
   if(!Number.isSafeInteger(m.step)||m.step<1||m.step>run.required||m.step>run.step+1)
    return {error:'Care for the puppy one step at a time.'};
   if(m.step<=run.step)return {visit:run.visit,step:run.step};
   if(now-run.lastAt<200)return {error:'Slow and gentle.',retry:true};
   run.step=m.step;run.lastAt=now;
   return {visit:run.visit,step:run.step};
  }
  if(run.step!==run.required||now-run.lastAt<450)return {error:'Finish helping the puppy before returning it.',retry:true};
  if(run.done)return {error:'This puppy already went home.'};
  const old=p.vetVisitReceipts,before=p.stars,earned=Math.min(2,Number.MAX_SAFE_INTEGER-before);
  p.stars=before+earned;p.vetVisitReceipts=[...receipts.slice(-31),{visit:run.visit,step:run.required,earned}];
  try{store.save();}
  catch{
   let committed=false;
   try{
    const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[p.username];
    committed=saved?.stars===p.stars&&saved.vetVisitReceipts?.some(r=>r.visit===run.visit);
   }catch{}
   if(!committed){
    p.stars=before;
    if(old===undefined)delete p.vetVisitReceipts;else p.vetVisitReceipts=old;
    run.retry=true;
    return {error:'Stars could not save. Retry the handoff.',retry:true};
   }
  }
  run.done=true;
  return {visit:run.visit,step:run.required,earned,complete:true};
 }
 return {apply};
}
