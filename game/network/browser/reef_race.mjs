import {readFileSync} from 'node:fs';

const cfg=JSON.parse(readFileSync(new URL('./reef_race.json',import.meta.url),'utf8'));
const last=cfg.gates.length-1, total=last*2+1;
const point=p=>[p.x,p.y,p.z];
const distance=(a,b)=>Math.hypot(a[0]-b[0],a[1]-b[1],a[2]-b[2]);
const grid=i=>[51,-3.3,10+[0,-.66,.66,-1.32,1.32,1.8][i]];
const gate=i=>last-Math.abs(last-i);
const normals=cfg.gates.map((_,i)=>{
 const a=cfg.gates[Math.max(0,i-1)],b=cfg.gates[Math.min(last,i+1)];
 const x=b[0]-a[0],z=b[2]-a[2],len=Math.hypot(x,z);
 return [x/len,z/len];
});
function crossed(steps,a,b){
 const i=gate(steps),center=cfg.gates[i],[nx,nz]=normals[i];
 const depth=p=>((p[0]-center[0])*nx+(p[2]-center[2])*nz)*(steps<=last?1:-1);
 const from=depth(a),to=depth(b);
 if(from>0||to<0||to-from<.00001)return false;
 return distance(center,a.map((v,j)=>v+(b[j]-v)*from/(from-to)))<=cfg.radius;
}
const empty={best:0,out:0,back:0,finishes:0,wins:0,cups:0};
export function raceRecord(profile){
 const r=profile.reefRace;
 if(r===undefined)return {...empty};
 if(!r||!Object.keys(empty).every(k=>Number.isSafeInteger(r[k])&&r[k]>=0&&r[k]<=1e9)||
    r.cups>15||r.wins>r.finishes||r.best>cfg.limitMs||r.out>r.best||r.back>r.best)return null;
 return Object.fromEntries(Object.keys(empty).map(k=>[k,r[k]]));
}
function award(store,p,r){
 const profile=p.profile,old=raceRecord(profile);
 if(!store||!old||old.finishes>=1e9)return null;
 const next={...old,finishes:old.finishes+1,cups:old.cups|1};
 const pb=!old.best||r.time<old.best;
 let earned=old.finishes?cfg.repeat:cfg.first;
 if(r.time<cfg.fastMs)next.cups|=2;
 if(pb&&old.best){earned+=cfg.improved;next.cups|=4;}
 if(!r.solo&&r.rank===1&&r.competed){earned+=cfg.victory;next.cups|=8;next.wins++;}
 if(pb)next.best=r.time;
 if(!old.out||r.split<old.out)next.out=r.split;
 if(!old.back||r.time-r.split<old.back)next.back=r.time-r.split;
 const stars=profile.stars+earned;
 if(!Number.isSafeInteger(stars))return null;
 const before={reefRace:profile.reefRace,stars:profile.stars};
 Object.assign(profile,{reefRace:next,stars});
 try{store.save();}
 catch{
  // A backup write can fail after the primary was committed.
  let disk;
  try{disk=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];}catch{}
  if(disk?.stars!==stars||disk?.reefRace?.finishes!==next.finishes||disk?.reefRace?.best!==next.best){
   Object.assign(profile,before);
   return null;
  }
 }
 return {earned,newCups:next.cups^old.cups,pb};
}

// Only the host consumes movement samples. No gate number, time or payout
// is accepted from a client. Solo trials never enter the shared starting grid.
export function createReefRace(store,onSaved){
 const races=new Map(),group=[];
 let serial=0;
 function leave(p){
  const index=group.indexOf(p);
  if(index>=0){
   const finisher=races.get(p);
   if(finisher.time)for(const q of group)races.get(q).departed.push({nick:p.profile.username,steps:total,time:finisher.time,rank:finisher.rank});
   group.splice(index,1);
  }
  races.delete(p);
 }
 function request(p,action,now){
  if(action==='leave'){leave(p);return;}
  if(p.zone!=='reef'||!['ride','boost'].includes(p.seaScooter)||now-p.updated>1500||distance(point(p),cfg.buoy)>10)return;
  if(action==='start'){
   if(group.length<2||group[0]!==p||races.get(p).phase!=='lobby')return;
   group.forEach((q,seat)=>Object.assign(races.get(q),{seat,phase:'count',start:now+cfg.readyMs}));
   return;
  }
  if(!['solo','join'].includes(action)||races.has(p))return;
  const solo=action==='solo';
  if(!solo&&(group.length>=cfg.capacity||group.length&&races.get(group[0]).phase!=='lobby'))return;
  races.set(p,{heat:++serial,solo,phase:solo?'count':'lobby',seat:solo?0:group.length,
   start:now+cfg.readyMs,seen:now,steps:0,split:0,time:0,point:point(p),credit:3,distance:0,
   rank:0,departed:[],competed:false});
  if(!solo)group.push(p);
 }
 function advance(all,now){
  for(const [p,r] of races){
   if(!all.includes(p)||now-r.seen>3500||r.time&&now-r.finished>20000||
      ['count','run'].includes(r.phase)&&now-r.start>cfg.limitMs){leave(p);continue;}
   if(r.phase==='count'&&now>=r.start)r.phase='run';
  }
 }
 function observe(p,now){
  const r=races.get(p);
  if(!r)return;
  if(p.zone!=='reef'||!['ride','boost'].includes(p.seaScooter)){leave(p);return;}
  const prev=r.point,at=point(p),dt=Math.max(0,now-r.seen);
  r.seen=now;r.point=at;
  if(r.phase==='finish')return;
  if(r.phase==='lobby'){if(distance(at,cfg.buoy)>10)leave(p);return;}
  if(now<r.start){
   if(r.start-now<1100&&distance(at,grid(r.seat))>1.4)leave(p);
   return;
  }
  r.phase='run';
  const elapsed=now-r.start;
  r.credit=Math.min(10,r.credit+dt*.022)-distance(prev,at);
  if(r.credit<0||elapsed>cfg.limitMs||p.x<38||p.x>116||p.z>24||p.z< -52){leave(p);return;}
  if(crossed(r.steps,prev,at)){
   r.steps++;
   if(r.steps===last+1)r.split=elapsed;
   if(r.steps===total){
    r.phase='finish';r.time=elapsed;r.finished=now;r.rank=1+r.departed.length;
    if(!r.solo)for(const q of group){
     if(q===p)continue;
     const other=races.get(q);
     if(other.time)r.rank++;
     if(other.steps>=1)r.competed=true;
    }
    r.reward=award(store,p,r);
    if(r.reward)onSaved(p);
    return;
   }
  }
  r.distance=distance(at,cfg.gates[gate(r.steps)]);
 }
 function view(p,now){
  const r=races.get(p);
  const open=!group.length||races.get(group[0]).phase==='lobby'?group.length:-1;
  if(!r)return {phase:'idle',open};
  const order=r.solo?[p]:group.slice();
  if(['run','finish'].includes(r.phase))order.sort((a,b)=>{
   const x=races.get(a),y=races.get(b);
   return y.steps-x.steps||(x.time?x.rank-y.rank:x.distance-y.distance);
  });
  const rows=order.map(q=>({nick:q.profile.username,steps:races.get(q).steps,time:races.get(q).time}));
  for(const {nick,steps,time,rank} of [...r.departed].sort((a,b)=>a.rank-b.rank))rows.splice(rank-1,0,{nick,steps,time});
  return {phase:r.phase,open,heat:r.heat,solo:r.solo,seat:r.seat,rank:r.rank||order.indexOf(p)+1+r.departed.length,
   rows,competed:r.competed,ms:r.time||Math.abs(now-r.start),split:r.split,steps:r.steps,...(r.reward?{reward:r.reward}:{})};
 }
 return {request,observe,advance,view,leave};
}
