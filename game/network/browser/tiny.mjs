// Story progress never touches Stars or any of the outdoor inventories.
import {readFileSync} from 'node:fs';
const trail=JSON.parse(readFileSync(new URL('../../tiny/trail.json',import.meta.url),'utf8'));
const within=(p,[room,x,y,z])=>p.tinyArea===room && Math.hypot(p.x-x,p.y-y,p.z-z)<4.6;
const bounded=(v,max)=>Number.isInteger(v)&&v>=0&&v<=max;
const REPAIRED=4096;
export function tinyState(profile){
 const v=profile?.tiny;
 return v&&bounded(v.bits,8191)&&bounded(v.home,4)&&bounded(v.paint,5)
   ? {bits:v.bits,home:v.home,paint:v.paint} : {bits:0,home:0,paint:0};
}
export function tinyPose(m){
 if(!bounded(m.area,5)||!bounded(m.ride,7)||(m.ride===7&&m.area!==0)||Math.abs(m.x)>18||m.z>15||m.z< -100||m.y< -8||m.y>24)return null;
 return {tinyArea:m.area,tinyRide:m.ride};
}
export function tinyAction(p,m,accounts,now){
 if(p.zone!=='tiny'||now<(p.tinyNext??0))return;
 const v=tinyState(p.profile);
 if(m.action==='take'&&bounded(m.item,11)&&within(p,trail.items[m.item])){
  if(v.bits&(1<<m.item))return;
  v.bits|=1<<m.item;
 }else if(m.action==='repair'&&within(p,trail.machine)&&(v.bits&31)===31&&!(v.bits&REPAIRED)){
  v.bits|=REPAIRED;
 }else if(m.action==='work'&&within(p,trail.workbench)){
  if(v.home===4)v.paint=(v.paint+1)%6;
  else if(v.bits&(1<<[6,5,7,8][v.home]))v.home++;
  else return;
 }else if(m.action==='invite'&&within(p,trail.bell)){
  if(now>=(p.tinyBell??0))p.tinyBell=now+20000;
  return;
 }else return;
 p.tinyNext=now+(m.action==='work'?450:90);
 const previous=p.profile.tiny;
 p.profile.tiny=v;
 p.tinyError=false;
 try{accounts?.save();}
 catch{
  // A backup error can occur after the primary was atomically replaced.
  try{
   const saved=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[p.profile.username]?.tiny;
   if(saved?.bits===v.bits&&saved.home===v.home&&saved.paint===v.paint)return;
  }catch{}
  p.profile.tiny=previous;
  p.tinyError=true;
 }
}
export function tinySnapshot(q,all,now,visible){
 if(q.zone==='town')return tinyState(q.profile).bits&REPAIRED?{shrinkRay:true}:{};
 if(q.zone!=='tiny')return {};
 const tiny={...tinyState(q.profile),area:q.tinyArea,failed:!!q.tinyError};
 const family=all.filter(p=>p.zone==='tiny'&&visible(q,p));
 const host=family.find(p=>p.tinyArea===5&&p.tinyBell>now);
 if(host)tiny.invite=host.profile.username;
 if(q.tinyArea===5){
  // Only connected family members. Never list private or offline accounts.
  tiny.plots=family.sort((a,b)=>a.profile.id-b.profile.id).slice(0,16).map(p=>{
   const {home,paint}=tinyState(p.profile);
   return {name:p.profile.username,home,paint,self:p===q};
  });
 }
 if(q.tinyArea===0){
  const giant=all.find(p=>p.zone==='town'&&p.grounded&&!p.vehicleSeat&&!p.glide&&p.y<2&&
   Math.abs(p.x-20)<6&&Math.abs(p.z-47)<7&&visible(q,p));
  if(giant){
   const row=giant.profile;
   tiny.giant={name:row.username,x:giant.x,z:giant.z,yaw:giant.yaw,moving:giant.moving};
  }
 }
 return {tiny};
}
