import {readFileSync} from 'node:fs';

const {sites,inner,outer,height,sweep,stars,bonus}=JSON.parse(readFileSync(new URL('./reef_night.json',import.meta.url)));
export const nightLog=profile=>Number.isInteger(profile.nightLog)&&profile.nightLog>=0&&profile.nightLog<=15?profile.nightLog:0;

// Track the signed angle ourselves. Backtracking unwinds the loop. A leap across
// the jelly or a long break between samples starts another attempt.
export function observeBloom(p,now){
 if(p.zone!=='reef'||!p.nightDive||p.seaScooter){
  p.orbit=null;
  return;
 }
 const mask=nightLog(p.profile);
 for(let i=0;i<sites.length;i++){
  if(mask&(1<<i))continue;
  const [x,y,z]=sites[i],r=Math.hypot(p.x-x,p.z-z);
  if(r<inner-.25||r>outer+.45||Math.abs(p.y-y)>height+.4)continue;
  const a=Math.atan2(p.z-z,p.x-x);
  const prev=p.orbit;
  let arc=0;
  if(prev?.site===i&&now-prev.time<1800){
   const delta=Math.atan2(Math.sin(a-prev.a),Math.cos(a-prev.a));
   if(Math.abs(delta)<=Math.min(1.42,.23+(now-prev.time)*.0041))arc=prev.arc+delta;
  }
  p.orbit={site:i,a,arc,time:now};
  return;
 }
 p.orbit=null;
}

export function lightBloom(accounts,p,m,now){
 const profile=p.profile,before=nightLog(profile),orbit=p.orbit;
 if(!orbit||p.zone!=='reef'||!p.nightDive||p.seaScooter||m.site!==orbit.site||
    now-orbit.time>1600||Math.abs(orbit.arc)<sweep-.42||before!==m.previous||
    (profile.nightLog??0)!==before||(before&(1<<orbit.site)))return false;
 const next=before|(1<<orbit.site);
 const balance=profile.stars+stars+(next===15?bonus:0);
 if(!Number.isSafeInteger(balance))return false;
 const old={nightLog:profile.nightLog,stars:profile.stars};
 Object.assign(profile,{nightLog:next,stars:balance});
 try{accounts.save();}
 catch{
  let disk;
  try{disk=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[profile.username];}catch{}
  if(disk?.nightLog!==next||disk?.stars!==balance){
   Object.assign(profile,old);
   return false;
  }
 }
 p.orbit=null;
 return true;
}
