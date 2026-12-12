import {randomBytes} from 'node:crypto';
import {readFileSync} from 'node:fs';

const ID=/^[a-f0-9]{24}$/;
const validId=value=>typeof value==='string'&&ID.test(value);
const fields={start:['request'],step:['order','step'],serve:['order'],end:['request']};
export function createNurseryProgress(store,rules){
 const orders=new WeakMap();
 const atBench=(peer,now)=>peer.zone==='town'&&peer.grounded===true&&
  [peer.x,peer.y,peer.z,peer.updated].every(Number.isFinite)&&now>=peer.updated&&now-peer.updated<=1800&&
  Math.abs(peer.y-.06)<=.50&&Math.abs(peer.x-rules.x)<=rules.halfWidth&&
  peer.z>=rules.frontZ&&peer.z<=rules.backZ;
 const done=(order,earned)=>({order,step:rules.steps+1,earned,complete:true});
 return {
  apply(peer,m,now){
   const p=peer.profile;
   if(!p||!Object.hasOwn(fields,m.operation)||!fields[m.operation].every(key=>Object.hasOwn(m,key))||
    Object.keys(m).some(key=>!['type','action','operation',...fields[m.operation]].includes(key))||
    !validId(m.operation==='start'||m.operation==='end'?m.request:m.order))
    return {error:'Invalid potting request.'};
   let run=orders.get(peer);
   if(m.operation==='end'){
    if(run?.request===m.request)orders.delete(peer);
    return {silent:true};
   }
   const receipts=Array.isArray(p.nurseryReceipts)?p.nurseryReceipts:[];
   if(m.operation==='serve'){
    const prior=receipts.find(row=>row.order===m.order);
    if(prior)return done(prior.order,prior.earned);
   }
   if(!p.jobMembership.includes('nursery'))return {error:'Talk to the nursery lead first.'};
   if(!atBench(peer,now))return {error:'Stand by the potting bench.',retry:true};
   if(p.work.name!==null||p.job.stage!=='none'||p.starter.run)return {error:'Finish your current activity first.'};
   if(m.operation==='start'){
    if(run?.request===m.request)return {request:run.request,order:run.order,step:run.step};
    if(run&&!run.done&&now-run.last<10000)return {error:'Finish your current order first.'};
    run={request:m.request,order:randomBytes(12).toString('hex'),step:0,last:now,done:false};
    orders.set(peer,run);
    return {request:run.request,order:run.order,step:0};
   }
   if(!run||run.order!==m.order||run.done)return {error:'Start a new potting order.'};
   if(m.operation==='step'){
    if(!Number.isInteger(m.step)||m.step<1||m.step>rules.steps||m.step>run.step+1)
     return {error:'Follow the potting steps in order.'};
    if(m.step>run.step){
     if(now-run.last<110)return {error:'Setting the pot in place…',retry:true};
     run.step=m.step;run.last=now;
    }
    return {order:run.order,step:run.step};
   }
   if(run.step!==rules.steps)return {error:'Finish potting the flower before using the tray.'};
   const before=p.stars,old=p.nurseryReceipts,earned=Math.min(rules.reward,Number.MAX_SAFE_INTEGER-before);
   p.stars+=earned;
   p.nurseryReceipts=[...receipts.slice(-31),{order:run.order,earned}];
   try{store.save();}
   catch{
    let committed=false;
    try{
     const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[p.username];
     committed=saved?.stars===p.stars&&saved.nurseryReceipts?.some(r=>r.order===run.order&&r.earned===earned);
    }catch{}
    if(!committed){
     p.stars=before;
     if(old===undefined)delete p.nurseryReceipts;else p.nurseryReceipts=old;
     return {error:'Could not save your Star. Try the tray again.',retry:true};
    }
   }
   run.done=true;
   return done(run.order,earned);
  }
 };
}
