import {readFileSync} from 'node:fs';

const read=name=>JSON.parse(readFileSync(new URL('../../balloon_climb/'+name,import.meta.url),'utf8'));
const decks=read('star_decks.json');
const {gates,goldRadius,goldStars,pad}=read('star_rules.json');

export function landingStars(distance){
 if(distance<=pad.bullseye)return pad.stars;
 if(distance>pad.edge)return 0;
 return Math.max(1,Math.min(pad.stars-1,Math.round(pad.stars*(pad.edge-distance)/(pad.edge-pad.bullseye))));
}

// Crossings are exact physics samples between the less frequent movement
// packets. Only the server chooses amounts. Keep one run per account, including
// across a reconnect, and consume each pickup, gate and touchdown at most once.
export function createBalloonStars(store){
 const runs=new WeakMap();
 function begin(p){
  const run={phase:'climb',pins:new Set(),gate:-1,approach:false};
  runs.set(p.profile,run);
  return run;
 }
 function observe(p,pose,now){
  const run=runs.get(p.profile);
  if(pose.zone==='balloon_climb'){
   const base=pose.y<.3 && Math.abs(pose.z)<4;
   const r=!run || (base && (run.restart || p.zone!=='balloon_climb')) ? begin(p) : run;
   if(pose.y>=825 && pose.y<895 && pose.z< -2700)r.approach=true;
   if(r.phase==='climb' && r.approach && pose.grounded && Math.abs(pose.y-900)<.25 &&
      Math.abs(pose.x)<=4.6 && Math.abs(pose.z+3185)<=3.5)r.phase='dock';
  }else if(run && pose.zone==='town' && pose.dive==='fall' && pose.y>=890 && run.phase==='dock'){
   run.phase='flight';
   run.start=now;
  }else if(run && pose.zone!=='private' && !pose.dive){
   runs.delete(p.profile);
  }
 }
 function save(profile,earned){
  if(!earned)return true;
  const before=profile.stars;
  if(!Number.isSafeInteger(before+earned))return false;
  profile.stars+=earned;
  try{store.save();return true;}
  catch{
   // The primary file may already have been committed before a backup error.
   try{
    const disk=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];
    if(disk?.stars===profile.stars)return true;
   }catch{}
   profile.stars=before;
   return false;
  }
 }
 function collect(p,m,now){
  const run=runs.get(p.profile);
  if(!run || p.vehicleSeat || now-p.updated>2000)return null;
  if(m.kind==='restart' && p.zone==='balloon_climb'){
   run.restart=true;
   return 0;
  }
  if(![m.x,m.y,m.z].every(Number.isFinite) || !Number.isInteger(m.index) ||
     Math.hypot(m.x-p.x,m.z-p.z)>5 || Math.abs(m.y-p.y)>12)return null;
  let amount,commit;
  if(m.kind==='pin'){
   if(p.zone!=='balloon_climb' || run.phase!=='climb' || run.pins.has(m.index))return null;
   const deck=decks[m.index];
   if(!deck)return null;
   const [x,y,z,rx,rz]=deck;
   if(Math.abs(m.x-x)>rx+.001 || Math.abs(m.z-z)>rz+.001 || Math.abs(m.y-y)>.23 || Math.abs(p.y-y)>3)return null;
   amount=1;
   commit=()=>run.pins.add(m.index);
  }else{
   if(run.phase!=='flight'||p.zone!=='town'||!p.dive)return null;
   if(m.kind==='ring'){
    if(m.index<=run.gate || m.index>=gates.length)return null;
    const [x,y,z,r,value,dx]=gates[m.index];
    if(Math.abs(m.y-y)>.01 || now-run.start<(900-y)*25 || p.dive!==(y<100?'chute':'fall'))return null;
    const distance=Math.hypot(m.x-x,m.z-z);
    if(dx && Math.hypot(m.x-x-dx,m.z-z)<=goldRadius+.00001)amount=goldStars;
    else if(distance<=r+.00001)amount=value;
    else return null;
    commit=()=>{run.gate=m.index};
   }else if(m.kind==='land'){
    if(p.dive!=='chute'||p.y>4||Math.abs(m.y)>.25||now-run.start<30000)return null;
    amount=landingStars(Math.hypot(m.x-pad.x,m.z-pad.z));
    commit=()=>{run.phase='done'};
   }else return null;
  }
  if(!save(p.profile,amount))return null;
  commit();
  return amount;
 }
 return {observe,collect};
}
