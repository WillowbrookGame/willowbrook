import {readFileSync} from 'node:fs';

const id=/^[a-f0-9]{24}$/;
const fields={start:['kind','color'],step:['step','tool','target'],finish:[]};
export function createSalonProgress(store){
 const orders=new WeakMap();
 return {apply(peer,m,now){
  const p=peer.profile;
  if(!p||typeof m.request!=='string'||!id.test(m.request)||!Object.hasOwn(fields,m.operation)||
     Object.keys(m).some(key=>!['type','action','operation','request',...fields[m.operation]].includes(key)))
   return {error:'Invalid salon request.'};
  const receipts=Array.isArray(p.salonReceipts)?p.salonReceipts:[];
  const prior=receipts.find(r=>r.request===m.request);
  if(prior&&(m.operation==='start'||m.operation==='finish'))
   return {step:prior.step,earned:prior.earned,complete:true};
  if(!p.jobMembership.includes('salon'))return {error:'Talk to the stylist first.'};
  if(peer.zone!=='salon'||!peer.grounded||peer.rest||![peer.x,peer.y,peer.z,peer.updated].every(Number.isFinite)||
     now-peer.updated>1800||now<peer.updated||Math.abs(peer.y)>.70||peer.z< -2.62||Math.hypot(peer.x-5.10,peer.z+1.89)>1.70)
   return {error:'Stand by the styling chair.',retry:true};
  if(p.work.name!==null||p.job.stage!=='none'||p.starter.run)return {error:'Finish your current activity first.',retry:true};
  let run=orders.get(peer);
  if(m.operation==='start'){
   if(!['trim','ribbon'].includes(m.kind)||!Number.isInteger(m.color)||m.color<0||m.color>2)
    return {error:'Invalid styling request.'};
   if(run?.request!==m.request){
    run={request:m.request,kind:m.kind,color:m.color,steps:[],last:now};
    orders.set(peer,run);
   }
   return {step:run.steps.length};
  }
  if(run?.request!==m.request)return {error:'Reconnecting to the salon.',restart:true};
  const count=run.kind==='trim'?6:4;
  if(m.operation==='step'){
   if(!Number.isInteger(m.step)||m.step<1||m.step>count||m.step>run.steps.length+1||
      !Number.isInteger(m.target)||m.target<0||m.target>2)
    return {error:'Follow the styling steps in order.'};
   const tool=m.step<=3?'brush':run.kind==='trim'?'scissors':'ribbon';
   if(m.tool!==tool||(tool==='ribbon'&&m.target!==run.color))return {error:'Use the requested tool or ribbon.'};
   const key=tool+':'+m.target;
   if(m.step<=run.steps.length)return run.steps[m.step-1]===key?{step:m.step}:{error:'That step is already finished.'};
   if(run.steps.includes(key))return {error:'Style a different section.'};
   if(now-run.last<110)return {error:'Finishing that step.',retry:true};
   run.steps.push(key);
   run.last=now;
   return {step:m.step};
  }
  if(run.steps.length!==count)return {error:'Finish styling the customer first.'};
  const before=p.stars,old=p.salonReceipts,earned=Math.min(1,Number.MAX_SAFE_INTEGER-before);
  const receipt={request:m.request,step:count,earned};
  p.stars+=earned;
  p.salonReceipts=[...receipts,receipt];
  try{store.save();}
  catch{
   let committed=false;
   try{
    const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[p.username];
    committed=saved?.stars===p.stars&&saved.salonReceipts?.some(r=>r.request===m.request&&r.earned===earned);
   }catch{}
   if(!committed){
    p.stars=before;
    if(old===undefined)delete p.salonReceipts;else p.salonReceipts=old;
    return {error:'Could not save your Star. Retrying.',retry:true};
   }
  }
  orders.delete(peer);
  return {step:count,earned,complete:true};
 }};
}
