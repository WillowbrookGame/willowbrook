import {readFileSync} from 'node:fs';

export const rules=JSON.parse(readFileSync(new URL('../../park/mow_rules.json',import.meta.url),'utf8'));
export const parkReward=classes=>rules.rewards[classes?.park?.tier]??rules.rewards[0];
const [x0,z0,w,h]=rules.lawn, width=w/rules.cell, depth=h/rules.cell;
const contained=(x,z,[left,top,w,h],padding=0)=>x>=left-padding&&x<left+w+padding&&z>=top-padding&&z<top+h+padding;
const xFor=i=>x0+(i+.5)*rules.cell, zFor=j=>z0+(j+.5)*rules.cell;
const layout=new Int8Array(width*depth).fill(-1);
export const totals=[0,0,0,0];
for(let j=0;j<depth;j++)for(let i=0;i<width;i++){
 const x=xFor(i),z=zFor(j);
 if(!contained(x,z,rules.lawn,-rules.edge)||rules.paths.some(r=>contained(x,z,r,rules.edge))||rules.obstructions.some(r=>contained(x,z,r)))continue;
 const quadrant=Number(x>=x0+w/2)+2*Number(z>=z0+h/2);
 layout[j*width+i]=quadrant;totals[quadrant]++;
}
if(totals.some((n,i)=>n!==rules.denominators[i]))throw Error('Park coverage geometry does not match authored Town terrain.');
const point=(p)=>Array.isArray(p)&&p.length===2&&p.every(Number.isFinite);
const near=(p)=>Math.hypot(p.x-rules.bay[0],p.z-rules.bay[1])<=rules.bayRadius;
const onGround=(p,now)=>p.zone==='town'&&p.grounded===true&&!p.rest&&
 [p.x,p.y,p.z,p.updated].every(Number.isFinite)&&now>=p.updated&&now-p.updated<1800&&Math.abs(p.y)<.6;
const ready=s=>s.count.every((n,i)=>n>=Math.ceil(totals[i]*rules.target));
function paint(s,x,z){
 const r=rules.deck, unit=rules.cell;
 for(let j=Math.max(0,Math.floor((z-r-z0)/unit));j<Math.min(depth,Math.ceil((z+r-z0)/unit));j++)
  for(let i=Math.max(0,Math.floor((x-r-x0)/unit));i<Math.min(width,Math.ceil((x+r-x0)/unit));i++){
   const index=j*width+i,quadrant=layout[index];
   if(quadrant>=0&&!s.mask[index]&&(x-xFor(i))**2+(z-zFor(j))**2<=r*r){s.mask[index]=1;s.count[quadrant]++;}
  }
}

export function createParkMowing(store){
 const runs=new WeakMap();
 return {moved(peer,pose){
  const s=runs.get(peer);
  if(!s)return;
  if(pose.zone!=='town')runs.delete(peer);
  else if(!contained(pose.x,pose.z,rules.lawn,3.1)){
   // Freeze completed coverage until the client's finish packet arrives.
   if(ready(s))s.returned=true;
   else runs.delete(peer);
  }
 },apply(peer,m,now){
  const p=peer.profile, op=m.operation;
  if(!p||!['start','cut','finish','end'].includes(op)||typeof m.request!=='string'||!/^[0-9a-f]{24}$/.test(m.request)||
     Object.keys(m).some(k=>!['type','action','operation','request',...(op==='cut'?['points']:[])].includes(k)))
   return {error:'Invalid mower request.'};
  const s=runs.get(peer);
  if(op==='end'){if(s?.request===m.request)runs.delete(peer);return {silent:true};}
  const receipts=p.parkMowingReceipts??[];
  const paid=receipts.find(r=>r.request===m.request);
  if(paid)return op==='finish'?{earned:paid.earned,complete:true}:{error:'That mowing shift was already saved.'};
  if(!p.jobMembership.includes('park'))return {error:'Talk to the Mayor at City Hall, north of the Village Green.'};
  if(p.work.name!==null||p.job.stage!=='none'||p.starter.run)return {error:'Finish your current activity first.'};
  const autoReturn=op==='finish'&&s?.returned&&peer.zone==='town';
  if(!autoReturn&&(!onGround(peer,now)||!contained(peer.x,peer.z,rules.lawn,3.1)))
   return {error:'Stand inside the park to use the mower.',retry:true};
  if(op==='start'){
   if(!near(peer))return {error:'Stand at the mower bay.'};
   if(s?.request===m.request)return {earned:0,complete:false};
   runs.set(peer,{request:m.request,mask:new Uint8Array(layout.length),count:[0,0,0,0],anchor:[peer.x,peer.z],at:now,budget:12});
   return {earned:0,complete:false};
  }
  if(s?.request!==m.request)return {error:'This mowing shift ended. Pick up the mower again.'};
  if(op==='cut'){
   if(s.returned)return {error:'The mower was already returned.'};
   if(!Array.isArray(m.points)||m.points.length<1||m.points.length>32||
      !m.points.every(pt=>point(pt)&&Math.hypot(pt[0]-peer.x,pt[1]-peer.z)<=2.8))
    return {error:'The mower lost track of your position. Start a new shift.'};
   const elapsed=Math.max(0,now-s.at), walked=Math.hypot(peer.x-s.anchor[0],peer.z-s.anchor[1]);
   if(walked>1.8+Math.min(elapsed,2200)*.006) return {error:'The mower moved too far. Start a new shift.'};
   const budget=Math.min(48,s.budget+elapsed*.085);
   if(budget<m.points.length) return {error:'The mower lost track of your movement. Start a new shift.'};
   s.anchor=[peer.x,peer.z];s.at=now;s.budget=budget-m.points.length;
   for(const [x,z] of m.points)paint(s,x,z);
   return {silent:true};
  }
  if(!autoReturn&&!near(peer))return {error:'Return to the bay or leave the park to collect your Stars.',retry:true};
  if(!ready(s))return {error:'Not all four lawns were recorded. Start a fresh shift.'};
  const previous=p.work.completed.park,original=p.parkMowingReceipts,stars=p.stars;
  const earned=Math.min(parkReward(p.classes),Number.MAX_SAFE_INTEGER-stars);
  p.stars+=earned;p.work.completed.park=now;
  p.parkMowingReceipts=[...receipts,{request:m.request,earned}];
  try{store.save();}
  catch{
   try{
    const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[p.username];
    if(saved?.stars===p.stars&&saved.parkMowingReceipts?.some(r=>r.request===m.request&&r.earned===earned)){
     runs.delete(peer);return {earned,complete:true};
    }
   }catch{}
   p.stars=stars;
   if(previous===undefined)delete p.work.completed.park;else p.work.completed.park=previous;
   if(original===undefined)delete p.parkMowingReceipts;else p.parkMowingReceipts=original;
   return {error:'Could not save your Stars. Return the mower again to retry.',retry:true};
  }
  runs.delete(peer);
  return {earned,complete:true};
 }};
}
