import {readFileSync} from 'node:fs';

const rules = JSON.parse(readFileSync(new URL('./reef_cargo.json', import.meta.url),'utf8'));
const [startX, floor, startZ] = rules.bag;
const [netX, top, netZ] = rules.net;
const [ventX, ,ventZ] = rules.vent;
const contact = (p, now) => p.zone === 'reef' && p.profile && now - p.updated < 2500;

// One haul per server. Match cargo_round.gd, including the short physics substeps.
// Keep connection references so a new sign-in cannot inherit a dangling rope.
export function createReefCargo() {
 let x=startX, y=floor, z=startZ, mode='rest', round=1, lead=null, helper=null;
 let remaining=0, last=null;
 const distance=p=>Math.hypot(x-p.x,y-p.y,z-p.z);
 function release(p) {
  if(helper===p) helper=null;
  else if(lead===p){
   lead=helper; helper=null;
   if(!lead){mode='drift'; remaining=rules.driftSeconds;}
  }
 }
 function request(p, action, trip, now) {
  if(trip!==round || !contact(p,now) || mode==='delivered')return;
  if(action==='release')return release(p);
  if(p===lead || p===helper || distance(p)>rules.reach)return;
  if(action==='attach' && !lead){lead=p; mode='tow';}
  else if(action==='help' && lead && !helper)helper=p;
 }
 function step(dt) {
  if(mode==='delivered'){
   remaining-=dt;
   if(remaining<=0){round++; x=startX; y=floor; z=startZ; mode='rest';}
   return;
  }
  let flow=y>rules.currentBottom && y<rules.currentTop ? rules.current : 0;
  if(lead){
   let tx=lead.x+1.35, ty=lead.y-.35, tz=lead.z-.35;
   if(helper){
    tx+=(helper.x-tx)*.32; ty+=(helper.y-.35-ty)*.32; tz+=(helper.z-tz)*.32;
    flow*=.22;
   }
   const amount=1-Math.exp(-4*dt);
   x+=(tx+flow*.42-x)*amount; y+=(ty-y)*amount; z+=(tz-z)*amount;
  }else{
   remaining-=dt;
   if(remaining>0){
    y+=(Math.hypot(x-ventX,z-ventZ)<rules.radius?3.7:rules.lift)*dt;
    x+=flow*dt;
   }else{
    y-=2.3*dt;
    if(y<=floor)mode='rest';
   }
  }
  x=Math.max(4.5,Math.min(16.5,x)); y=Math.max(floor,Math.min(top,y)); z=Math.max(-24.6,Math.min(-15,z));
  if(y < -14.1 && x < 6.6)z=Math.max(z,-17.35);
  if(mode!=='tow' && y < -14){
   for(const [cx,cz] of [[7,-17],[15,-19]]){
    const d=Math.hypot(x-cx,z-cz);
    if(d>=1.75)continue;
    x=Math.min(16.5,cx+(d>.01?(x-cx)/d:1)*1.75);
    z=cz+(d>.01?(z-cz)/d:0)*1.75;
   }
  }
  if(y>=top-1.1 && Math.hypot(x-netX,z-netZ)<=rules.radius){
   mode='delivered'; lead=helper=null;
   x=netX; y=top; z=netZ; remaining=rules.replaySeconds;
  }
 }
 function advance(online, now) {
  let dt=last===null?0:Math.min(.25,(now-last)/1000);
  last=now;
  for(const p of [helper,lead]){
   if(p && (!online.includes(p) || !contact(p,now) || distance(p)>rules.rope))release(p);
  }
  while(dt>0 && mode!=='rest'){
   const slice=Math.min(dt,1/60);
   step(slice); dt-=slice;
  }
 }
 function view(p) {
  return {viewer:p.profile.id,lead:lead?.profile.id??0,helper:helper?.profile.id??0,mode,round,x,y,z};
 }
 return {request,advance,view,release};
}
