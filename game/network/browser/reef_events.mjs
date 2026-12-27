import {readFileSync} from 'node:fs';

export const rules=JSON.parse(readFileSync(new URL('./reef_events.json',import.meta.url)));
const {schedule,course,depth,sound,stations,beats,periods,windows,survey,stars}=rules;
export function timetable(slots){
 const period=slots.reduce((n,entry)=>n+entry.duration,0);
 return elapsed=>{
  let time=elapsed%period;
  for(const entry of slots){
   if(time<entry.duration)return {...entry,time,cycle:Math.floor(elapsed/period),
    phase:entry.arrival===undefined?'active':time<entry.arrival?'approach':time<entry.departure?'berth':'voyage'};
   time-=entry.duration;
  }
  return null;
 };
}
export const eventAt=timetable(schedule);
export const inSound=(x,z)=>x>sound[0]&&x<=sound[1]&&z>=sound[2]&&z<=sound[3];
export const subLog=p=>Number.isInteger(p?.subLog)&&p.subLog>=0&&p.subLog<=15?p.subLog:0;
// Cubic Hermite interpolation in meters and seconds, matching reef_events.gd.
export function vessel(time){
 const n=course.findIndex((b,i)=>i&&time<=b[0]),a=course[n-1],b=course[n];
 const h=b[0]-a[0],u=(time-a[0])/h;
 const axis=i=>{
  const d=b[i]-a[i],v=h*a[i+2],w=h*b[i+2];
  return [a[i]+d*u*u*(3-2*u)+v*u*(1-u)**2-w*u*u*(1-u),6*u*(1-u)*d+(1-u)*(1-3*u)*v+u*(3*u-2)*w];
 };
 const [x,vx]=axis(1),[z,vz]=axis(2);
 const yaw=Math.hypot(vx,vz)<.0032?0:Math.atan2(vz,vx);
 return ([f,y,r])=>[x+f*Math.cos(yaw)-r*Math.sin(yaw),depth+y,z+f*Math.sin(yaw)+r*Math.cos(yaw)];
}
const distance=(p,q)=>Math.hypot(p.x-q[0],p.y-q[1],p.z-q[2]);
export const needle=(t,i)=>1-Math.abs(2*((t/periods[i])%1)-1);
function award(accounts,p,i){
 const before=subLog(p.profile),next=before|(1<<i),profile=p.profile;
 const balance=profile.stars+stars[i];
 if((profile.subLog??0)!==before||next===before||!Number.isSafeInteger(balance))return false;
 const old={subLog:profile.subLog,stars:profile.stars};
 Object.assign(profile,{subLog:next,stars:balance});
 try{accounts.save();}
 catch{
  let saved;
  try{saved=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[profile.username];}catch{}
  if(saved?.subLog!==next||saved?.stars!==balance){Object.assign(profile,old);return false;}
 }
 return true;
}
const {rotation,storm}=rules;
export const stormLog=p=>Number.isInteger(p?.stormLog)&&p.stormLog>=0&&p.stormLog<=15?p.stormLog:0;
export function sinking(lane,i,t){
 const [z,a,b]=storm.lanes[lane],age=t-storm.first-i*storm.gap;
 return [a+(b-a)*i/2,Math.max(storm.bed,-age*storm.sink[i]),z];
}
// One transaction per launch, including helpers who swam away or disconnected.
function pay(accounts,crew,stars,prize){
 const changes=[];
 for(const [username,id] of crew){
  const profile=accounts.state.profiles[username];
  if(!profile||profile.id!==id)continue;
  if((profile.stormLog??0)!==stormLog(profile)||!Number.isSafeInteger(profile.stars+stars))return false;
  changes.push({profile,stars:profile.stars,stormLog:profile.stormLog});
 }
 if(!changes.length)return false;
 for(const {profile} of changes){
  profile.stars+=stars;
  profile.stormLog=stormLog(profile)|(1<<prize);
 }
 try{accounts.save();}
 catch{
  let saved;
  try{saved=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles;}catch{}
  if(!changes.every(({profile:p})=>saved?.[p.username]?.stars===p.stars&&saved[p.username].stormLog===p.stormLog)){
   for(const {profile,...before} of changes)Object.assign(profile,before);
   return false;
  }
 }
 return true;
}
export function createReefEvents(random=Math.random){
 let epoch=null,current=null,helpers,latest;
 const pick=a=>a[Math.floor(random()*a.length)];
 function roll(start,cycle){
  const id=pick(Object.keys(rotation.duration).filter(id=>id!==current?.id));
  const next=start+rotation.min+Math.floor(random()*(rotation.max-rotation.min+1));
  const lane=id==='storm'?Math.floor(random()*storm.lanes.length):0;
  const loads=id==='storm'?storm.capacity.map(()=>[0,0,0,0,0]):[];
  current={id,cycle,start,next,lane,loads,crew:0};
  helpers=loads.map(()=>new Map());
  latest=new Map();
 }
 function visit(start,now){
  if(start===null){epoch=null;current=null;return null;}
  if(start!==epoch){epoch=start;roll(0,0);}
  const elapsed=Math.max(0,now-start)/1000;
  while(elapsed>=current.next)roll(current.next,current.cycle+1);
  const {id,cycle}=current,time=elapsed-current.start;
  if(time>=rotation.duration[id])return {id:'idle',cycle};
  if(id!=='kestrel')return {id,cycle,time};
  const ev=eventAt(time);
  if(time>=ev.duration)ev.phase='return';
  return {...ev,cycle};
 }
 function pump(accounts,p,m,start,now){
  const ev=visit(start,now),{index:i,side,revision}=m;
  if(ev?.id!=='storm'||ev.cycle!==m.cycle||!Number.isInteger(i)||i<0||i>=current.loads.length||
    ![0,1].includes(side)||p.zone!=='reef'||p.seaScooter||!(now-p.updated<=1800)||
    ev.time<storm.first+i*storm.gap||now-latest.get(p.profile.id)<storm.cooldown)return;
  const load=current.loads[i],point=sinking(current.lane,i,ev.time),cap=storm.capacity[i];
  if(load[2]||revision!==load[4]||load[side]>=cap||!(distance(p,point)<=storm.range))return;
  if(load[side]&&!load[1-side])return;
  const next=[...load];
  next[side]++;
  next[4]++;
  if(point[1]>storm.bed)next[3]=1;
  if(next[side]-next[1-side]>1)next[side]-=2;
  const crew=new Map(helpers[i]);
  if(next[side]>load[side])crew.set(p.profile.username,p.profile.id);
  let reward;
  if(next[0]===cap&&next[1]===cap){
   const stars=storm.stars[i]+storm.bonus*next[3],prize=pick(storm.loot);
   if(!pay(accounts,crew,stars,prize))return {failed:true};
   next[2]=Math.round(ev.time*1000);
   reward={crew,stars,prize};
  }
  helpers[i]=crew;
  current.loads[i]=next;
  latest.set(p.profile.id,now);
  return reward;
 }
 function observe(p,ev){
  if(p.zone!=='reef'||!ev||ev.id!=='kestrel'||p.seaScooter||!inSound(p.x,p.z)){
   p.service=p.aboard=null;
   return;
  }
  const ship=vessel(ev.time);
  if(p.aboard&&(p.aboard!==current||distance(p,ship([0,0,0]))>12))p.aboard=null;
  if(ev.phase!=='berth'){p.service=null;return;}
  if(distance(p,ship([0,0,0]))<=19)current.crew|=subLog(p.profile)&7;
  const i=stations.findIndex(v=>distance(p,ship(v))<4.1);
  if(i<0||i>2){p.service=null;return;}
  if(p.service?.i!==i||p.service.visit!==current||ev.time-p.service.last>2)
   p.service={visit:current,i,start:ev.time};
  p.service.last=ev.time;
 }
 function act(accounts,p,m,start,now){
  const ev=visit(start,now),log=subLog(p.profile),i=m.station;
  if(!ev||ev.id!=='kestrel'||ev.cycle!==m.cycle||p.zone!=='reef'||p.seaScooter||
     !inSound(p.x,p.z)||m.previous!==log||!(now-p.updated<=1800))return false;
  const ship=vessel(ev.time);
  if(i===-1){
   if(ev.phase!=='berth'||!(log&7)||((current.crew|log)&7)!==7||distance(p,ship(stations[3]))>4.1)return false;
   p.aboard=current;
   return true;
  }
  if(i===3){
   if(p.aboard!==current||ev.time<survey[0]-.25||ev.time>survey[1]+.65||
      distance(p,ship([7,0,0]))>4.4)return false;
   return award(accounts,p,3);
  }
  const job=p.service,taps=m.taps;
  if(!Number.isInteger(i)||i<0||i>2||ev.phase!=='berth'||job?.visit!==current||job.i!==i||
     distance(p,ship(stations[i]))>=4.1||!Array.isArray(taps)||taps.length!==beats[i].length)return false;
  // Require a fresh, uninterrupted stay at this panel and one hit per target.
  if(taps[0]<job.start-.32||Math.abs(taps.at(-1)-ev.time)>1.1||
     taps.some((t,k)=>!Number.isFinite(t)||t>ev.time+.32||t<ev.arrival||
       (k&&t-taps[k-1]<.17)||Math.abs(needle(t,i)-beats[i][k])>windows[i]+.003))return false;
  if(!award(accounts,p,i))return false;
  current.crew|=1<<i;
  p.service=null;
  return true;
 }
 return {visit,observe,act,pump,view:()=>current};
}
