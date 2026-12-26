import {readFileSync} from 'node:fs';

const rules = JSON.parse(readFileSync(new URL('./reef_cargo.json', import.meta.url),'utf8'));
const contact = (p, now) => p.zone === 'reef' && p.profile && now - p.updated < 2500;

// One haul per server. Match cargo_round.gd, including the short physics substeps.
// Keep connection references so a new sign-in cannot inherit a dangling rope.
export function createReefCargo() {
 let x,y,z,mode,round=0,stage,haul,charged,pulse,phase,lead=null,helper=null;
 let remaining=0, last=null;
 let ping={}, pingUntil=0;
 function nextHaul(){
  stage=round++ % rules.hauls.length;
  haul=rules.hauls[stage];
  [x,y,z]=haul.bag;
  charged=stage!==1;
  phase=pulse=0;
  mode='rest';
 }
 nextHaul();
 const near=at=>Math.hypot(x-at[0],z-at[2])<=rules.radius;
 const distance=p=>Math.hypot(x-p.x,y-p.y,z-p.z);
 function release(p) {
  if(helper===p) helper=null;
  else if(lead===p){
   lead=helper; helper=null;
   if(!lead){mode='drift'; remaining=rules.driftSeconds;}
  }
 }
 function request(p, action, trip, now) {
  if(trip!==round || !contact(p,now))return;
  if(action==='ping' && now>=pingUntil){
   if(Math.abs(p.x)>58 || p.z< -78 || p.z>(p.x>=0?72:26) || p.y< -30 || p.y>1)return;
   ping={id:p.profile.id,x:p.x,y:p.y,z:p.z};
   pingUntil=now+1000*rules.pingSeconds;
   return;
  }
  if(mode==='delivered'){
   if(action==='replay' && stage===2 && remaining<=0 && distance(p)<=rules.reach)nextHaul();
   return;
  }
  if(action==='release')return release(p);
  if(p===lead || p===helper || distance(p)>rules.reach)return;
  if(action==='attach' && !lead){lead=p; mode='tow';}
  else if(action==='help' && lead && !helper)helper=p;
 }
 function step(dt) {
  if(mode==='delivered'){
   remaining=Math.max(0,remaining-dt);
   if(remaining<=0 && stage<2)nextHaul();
   return;
  }
  const [netX,top,netZ]=haul.net;
  if(stage===2){
   phase=(phase+dt)%6;
   pulse=rules.surge*(.5-.5*Math.cos(phase*Math.PI/3));
  }
  let flow=stage===2?(x<rules.shelterX?0:pulse):rules.current;
  if(y<=haul.bottom || y>=haul.top)flow=0;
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
   if(remaining>0 && charged){
    y+=(haul.vent && near(haul.vent)?3.7:rules.lift)*dt;
    x+=flow*dt;
   }else{
    y-=2.3*dt;
   }
  }
  x=Math.max(haul.min[0],Math.min(haul.max[0],x));
  z=Math.max(haul.min[1],Math.min(haul.max[1],z));
  const bed=stage===2?-16.25-.42*Math.max(0,Math.min(30,-30-z)):haul.bag[1];
  if(!charged && near(haul.vent))charged=true;
  if(!lead && y<=bed)mode='rest';
  y=Math.max(bed,Math.min(charged?top:bed+.38,y));
  if(stage===0 && y < -14.1 && x < 6.6)z=Math.max(z,-17.35);
  if(stage===0 && mode!=='tow' && y < -14){
   for(const [cx,cz] of [[7,-17],[15,-19]]){
    const d=Math.hypot(x-cx,z-cz);
    if(d>=1.75)continue;
    x=Math.min(16.5,cx+(d>.01?(x-cx)/d:1)*1.75);
    z=cz+(d>.01?(z-cz)/d:0)*1.75;
   }
  }
  if(y>=top-1.1 && near(haul.net)){
   mode='delivered'; lead=helper=null;
   x=netX; y=top; z=netZ; remaining=rules.stampSeconds;
  }
 }
 function advance(online, now) {
  let dt=last===null?0:Math.min(.25,(now-last)/1000);
  last=now;
  if(ping.id && now>=pingUntil)ping={};
  for(const p of [helper,lead]){
   if(p && (!online.includes(p) || !contact(p,now) || distance(p)>rules.rope))release(p);
  }
  while(dt>0 && mode!=='rest'){
   const slice=Math.min(dt,1/60);
   step(slice); dt-=slice;
  }
 }
 function view(p) {
  return {viewer:p.profile.id,lead:lead?.profile.id??0,helper:helper?.profile.id??0,mode,round,
          charged,pulse,ping,replay:mode==='delivered'&&stage===2&&remaining<=0,x,y,z};
 }
 return {request,advance,view,release};
}
