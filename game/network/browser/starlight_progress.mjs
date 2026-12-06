import {randomBytes} from 'node:crypto';
import {readFileSync} from 'node:fs';

const ID=/^[a-f0-9]{24}$/;
const validId=v=>typeof v==='string'&&ID.test(v);
const fields={start:['request'],note:['run','index','lane'],finish:['run'],end:['request']};
// The client plays a short count-in from the server's scheduled start. This
// extra allowance covers one-way transport without replacing the visual window.
const LEAD=650,TOLERANCE=145;
export function createStarlightProgress(store,chart){
 const attempts=new WeakMap();
 const center=(peer,now)=>peer.zone==='town'&&peer.grounded===true&&!peer.vehicleSeat&&
  [peer.x,peer.y,peer.z,peer.updated].every(Number.isFinite)&&now>=peer.updated&&now-peer.updated<=1800&&
  Math.abs(peer.y-.4215)<=.38&&Math.abs(peer.x-54)<=2.1&&peer.z>=-50.4&&peer.z<=-45.85;
 const outcome=(run,hits,earned)=>({run,hits,earned,complete:true});
 return {
  apply(peer,m,now){
   const p=peer.profile;
   if(!p||!Object.hasOwn(fields,m.operation)||!fields[m.operation].every(k=>Object.hasOwn(m,k))||
    Object.keys(m).some(k=>!['type','action','operation',...fields[m.operation]].includes(k))||
    !validId(['start','end'].includes(m.operation)?m.request:m.run))return {error:'Invalid stage request.'};
   let attempt=attempts.get(peer);
   if(m.operation==='end'){
    if(attempt?.request===m.request)attempts.delete(peer);
    return {silent:true};
   }
   const rows=Array.isArray(p.starlightReceipts)?p.starlightReceipts:[];
   if(m.operation==='finish'){
    const saved=rows.find(r=>r.run===m.run);
    if(saved)return outcome(saved.run,saved.hits,saved.earned);
   }
   if(!p.jobMembership.includes('singing'))return {error:'Talk to the stage host to get hired.'};
   if(!center(peer,now))return {error:'Stand on the stage to play.',retry:true};
   if(p.work.name!==null||p.job.stage!=='none'||p.starter.run)return {error:'Finish your current activity first.'};
   if(m.operation==='start'){
    if(attempt?.request===m.request)return {request:attempt.request,run:attempt.run,startAt:attempt.startAt};
    if(attempt&&!attempt.done&&now<attempt.startAt+chart.end*1000+3000)
     return {error:'Finish your current performance first.'};
    attempt={request:m.request,run:randomBytes(12).toString('hex'),startAt:now+LEAD,hits:new Set(),done:false};
    attempts.set(peer,attempt);
    return {request:attempt.request,run:attempt.run,startAt:attempt.startAt};
   }
   if(!attempt||attempt.run!==m.run||attempt.done)return {error:'Start a new performance.'};
   const elapsed=now-attempt.startAt;
   if(m.operation==='note'){
    if(!Number.isInteger(m.index)||m.index<0||m.index>=chart.beats.length||!Number.isInteger(m.lane))
     return {error:'Invalid stage cue.'};
    const cue=chart.beats[m.index];
    if(cue.lane===m.lane&&Math.abs(elapsed-cue.at*1000)<=chart.window*1000+TOLERANCE)
     attempt.hits.add(m.index);
    return {silent:true};
   }
   if(elapsed<chart.end*1000)return {error:'The band is finishing the song.',retry:true};
   const hits=attempt.hits.size,before=p.stars,old=p.starlightReceipts;
   const earned=hits>=chart.goal?Math.min(chart.reward,Number.MAX_SAFE_INTEGER-before):0;
   p.stars+=earned;
   p.starlightReceipts=[...rows.slice(-31),{run:attempt.run,hits,earned}];
   try{store.save();}
   catch{
    let written=false;
    try{
     const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[p.username];
     written=saved?.stars===p.stars&&saved.starlightReceipts?.some(r=>r.run===attempt.run&&r.hits===hits&&r.earned===earned);
    }catch{}
    if(!written){
     p.stars=before;
     if(old===undefined)delete p.starlightReceipts;else p.starlightReceipts=old;
     return {error:'Could not save your performance. Retrying…',retry:true};
    }
   }
   attempt.done=true;
   return outcome(attempt.run,hits,earned);
  }
 };
}
