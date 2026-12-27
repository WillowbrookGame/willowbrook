import {inSound} from './reef_events.mjs';
import {inDeep,reefMinimum} from './reef_deep.mjs';
import {readFileSync} from 'node:fs';

const rules = JSON.parse(readFileSync(new URL('./reef_cargo.json', import.meta.url),'utf8'));
const contact = (p, now) => p.zone === 'reef' && p.profile && now - p.updated < 2500;

// Mirror mailboat_shark.gd. The client can request bubbles at its own pose,
// but cannot choose the target, reset the cooldown or report a collision.
function mailboatShark(){
 const r=rules.shark;
 const at=[11,-24.6,-61];
 let front=[0,0,1],bait=[],mode='watch',left=0,cool=0,angle=0;
 const view=()=>({at:[...at],front,mode,left,cool,bait:mode==='bubbles'?bait:[]});
 function distract(p){
  const here=[p.x,p.y,p.z];
  if(cool>0 || mode==='bump' || !here.every((v,i)=>v>=r.min[i] && v<=r.max[i]))return;
  bait=here;
  mode='bubbles'; left=r.bubbles; cool=r.refill;
 }
 function pickup(){
  if(mode==='clear'){mode='escape'; left=r.hide;}
 }
 function hidden(p){
  if(p.x<rules.shelterX)return true;
  const bed=-17.4-.42*Math.max(0,Math.min(30,-30-p.z));
  return p.y<=bed+r.height && r.kelp.some(([x,z])=>Math.hypot(p.x-x,p.z-z)<=r.radius);
 }
 function swim(target,speed,dt){
  const delta=target.map((v,i)=>v-at[i]);
  const d=Math.hypot(...delta);
  if(!d)return 0;
  front=delta.map(v=>v/d);
  for(let i=0;i<3;i++)at[i]+=front[i]*Math.min(d,speed*dt);
  return Math.max(0,d-speed*dt);
 }
 function seen(tube){
  const delta=tube.map((v,i)=>v-at[i]);
  const d=Math.hypot(...delta);
  return d<r.notice || (d<r.watch && delta.reduce((s,v,i)=>s+v*front[i],0)>.12*d);
 }
 function advance(dt,tube,diver){
  cool=Math.max(0,cool-dt);
  left=Math.max(0,left-dt);
  angle=(angle+dt*.49)%(2*Math.PI);
  const patrol=[13.8-2.8*Math.cos(angle),-24.6+1.9*Math.sin(angle),-61+7*Math.sin(angle)];
  if(mode==='bubbles' && left>0){
   const a=(r.bubbles-left)*1.85;
   swim([bait[0]+1.45*Math.cos(a),bait[1]+2.4,bait[2]+1.45*Math.sin(a)],6.4,dt);
   return false;
  }
  if(mode==='bump' && left>0){
   swim(patrol,4,dt);
   return false;
  }
  if(!diver){
   swim(patrol,3.6,dt);
   mode=seen(tube)?'watch':'clear'; left=0;
   return false;
  }
  if(tube[1]>=r.max[1] || tube[2]>=r.max[2]){
   mode='safe'; left=0;
  }else if(hidden(diver)){
   mode='cover'; left=r.hide;
  }else if((mode==='cover'||mode==='escape') && left>0){
   mode='escape';
  }else if(mode==='chase' || (mode==='warning' && left<=0)){
   mode='chase';
   if(swim(tube,r.speed,dt)<=r.bump){
    mode='bump'; left=r.grace;
    return true;
   }
   return false;
  }else if(mode==='warning' || seen(tube)){
   if(mode!=='warning')left=r.warning;
   mode='warning';
   swim(tube,.85,dt);
   return false;
  }else mode='clear';
  swim(patrol,3.6,dt);
  return false;
 }
 return {view,distract,pickup,advance};
}

// One haul per server. Match cargo_round.gd, including the short physics substeps.
// Keep connection references so a new sign-in cannot inherit a dangling rope.
export function createReefCargo() {
 let x,y,z,mode,round=0,stage,haul,charged,pulse,phase,lead=null,helper=null;
 let remaining=0, last=null, guard;
 let ping={}, pingUntil=0;
 function nextHaul(){
  stage=round++ % rules.hauls.length;
  haul=rules.hauls[stage];
  guard=stage===2?mailboatShark():null;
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
   const valley=p.x>=58&&p.x<=116&&p.z>=-108&&p.z<=24;
   const west=p.x>=-116&&p.x<=0&&p.z>=-234&&p.z<=-78;
   if((!valley&&!west&&!inSound(p.x,p.z)&&!inDeep(p.x,p.z)&&(Math.abs(p.x)>58||p.z< -78||p.z>72))||p.y<reefMinimum(p.x,p.z)||p.y>1)return;
   ping={id:p.profile.id,x:p.x,y:p.y,z:p.z};
   pingUntil=now+1000*rules.pingSeconds;
   return;
  }
  if(mode==='delivered'){
   if(action==='replay' && stage===2 && remaining<=0 && distance(p)<=rules.reach)nextHaul();
   return;
  }
  if(action==='decoy')return guard?.distract(p);
  if(action==='release')return release(p);
  if(p===lead || p===helper || distance(p)>rules.reach)return;
  if(action==='attach' && !lead){
   if(mode==='rest')guard?.pickup();
   lead=p; mode='tow';
  }
  else if(action==='help' && lead && !helper)helper=p;
 }
 function step(dt) {
  if(mode==='delivered'){
   remaining=Math.max(0,remaining-dt);
   if(remaining<=0 && stage<2)nextHaul();
   return;
  }
  if(guard?.advance(dt,[x,y,z],lead)){
   helper=null;
   release(lead);
  }
  if(mode==='rest')return;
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
  while(dt>0 && (mode!=='rest' || guard)){
   const slice=Math.min(dt,1/60);
   step(slice); dt-=slice;
  }
 }
 function view(p) {
  return {viewer:p.profile.id,lead:lead?.profile.id??0,helper:helper?.profile.id??0,mode,round,
          ...(guard && mode!=='delivered'?{guard:guard.view()}:{}),
          charged,pulse,ping,replay:mode==='delivered'&&stage===2&&remaining<=0,x,y,z};
 }
 return {request,advance,view,release};
}
