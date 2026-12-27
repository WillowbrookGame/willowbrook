import {readFileSync} from 'node:fs';
const rules=JSON.parse(readFileSync(new URL('./reef_deep.json',import.meta.url)));
const {bounds:[west,east,north,south],pockets,vents,widths,den,fans,answers,stars}=rules;
export const inDeep=(x,z)=>x>west&&x<=east&&z>=north&&(z<south||(z===south&&x<58));
function slope(t){
 t=Math.max(0,Math.min(1,t));
 return t*t*(3-2*t);
}
// The outward slopes meet the old 30 m shelves on all approaches.
export function reefMinimum(x,z){
 return inDeep(x,z)?-30-30*slope((x-12)/28)*slope((-z-132)/30)*slope((z+224)/28):-30;
}
export const deepLog=p=>Number.isInteger(p.deepLog)&&p.deepLog>=0&&p.deepLog<=stars.length?p.deepLog:0;
export function deepPrizes(p){
 const step=deepLog(p);
 return step===8?15:step>=4?7:step>=3?3:step>=1?1:0;
}
const distance=(p,[x,y,z])=>Math.hypot(p.x-x,p.y-y,p.z-z);

// Keep a run on the connection. Crossing the top alone never earns a crest.
// Allow some margin over the client radius for uneven pose delivery.
export function trackThermal(p){
 const i=deepLog(p.profile)-1;
 if(p.zone!=='reef'||i<0||i>1||(p.seaScooter&&p.seaScooter!=='manta')){
  p.updraft=0;
  return;
 }
 const [base,mid,top]=vents[i];
 const [a,b]=p.y<mid[1]?[base,mid]:[mid,top];
 const t=Math.min(1,Math.max(0,(p.y-a[1])/(b[1]-a[1])));
 const gap=Math.hypot(p.x-a[0]-(b[0]-a[0])*t,p.z-a[2]-(b[2]-a[2])*t);
 if(gap>widths[i]+.65||p.y<base[1]-5||p.y>top[1]+4)p.updraft=0;
 else if(p.y<=base[1]+3)p.updraft=1;
 else if(p.updraft&&Math.abs(p.y-mid[1])<=4)p.updraft=2;
}

export function visitDeep(accounts,p,m,now){
 const profile=p.profile,step=deepLog(profile);
 if(p.zone!=='reef'||!inDeep(p.x,p.z)||m.previous!==step||step>=stars.length||
    (profile.deepLog??0)!==step||!(now-p.updated<=2500))return false;
 if(step===0||step===3){
  const [x,y,z]=pockets[step===0?0:1];
  if(!(Math.hypot(p.x-x,p.z-z)<=4.6&&Math.abs(p.y-y)<=2.25))return false;
 }else if(step<=2){
  if(p.updraft!==2||!(distance(p,vents[step-1][2])<=widths[step-1]+1))return false;
 }else{
  const target=step===4?den:fans[step-5][answers[step-5]];
  if(p.seaScooter||!(distance(p,target)<=4.8))return false;
 }
 const balance=profile.stars+stars[step];
 if(!Number.isSafeInteger(balance))return false;
 const before={deepLog:profile.deepLog,stars:profile.stars};
 Object.assign(profile,{deepLog:step+1,stars:balance});
 try{accounts.save();}
 catch{
  let disk;
  try{disk=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[profile.username];}catch{}
  if(disk?.deepLog!==step+1||disk?.stars!==balance){
   Object.assign(profile,before);
   return false;
  }
 }
 p.updraft=0;
 return true;
}
