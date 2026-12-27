import {readFileSync} from 'node:fs';
import {cityPrizes} from './reef_city.mjs';

const rules=JSON.parse(readFileSync(new URL('./reef_nursery.json',import.meta.url)));
const {period,lanes,reach,arch,valves,flight,stars}=rules;
export function nurseryLog(profile){
 const n=profile.nurseryLog;
 return Number.isInteger(n)&&n>=0&&(n<=8||((n&15)===3&&n<=243))?n:0;
}
export const canRideManta=profile=>cityPrizes(profile)===15&&(nurseryLog(profile)&15)>=4;
export function nurseryPrizes(profile){
 const step=nurseryLog(profile)&15;
 return step===8?15:(1<<Math.max(0,Math.min(step-1,3)))-1;
}

// Each band gives departure times for which Ripple will reach this vent
// during slack water. The client never supplies the tide clock or reward.
export function nurseryOpen(n,now){
 const step=n&15,{centers,half}=lanes[step-1];
 return centers.every((center,j)=>{
  if(step===3&&j>0)center+=(((n>>4)&3)+j*((n>>6)&3))*period/4;
  const offset=((now-center)%period+period)%period;
  return Math.min(offset,period-offset)<=half+120;
 });
}

export function visitNursery(accounts,p,m,now){
 const old=nurseryLog(p.profile),step=old&15,cmd=m.command;
 if(p.zone!=='reef'||cityPrizes(p.profile)!==15||m.previous!==old||step===8||
    (p.profile.nurseryLog!=null&&p.profile.nurseryLog!==old)||
    !(now-p.updated<=2500)||![0,1,2].includes(cmd)||(cmd&&step!==3))return false;
 if(step>=4?p.seaScooter!=='manta':!!p.seaScooter)return false;
 const [x,y,z]=cmd?valves[cmd-1]:step<4?arch[step]:flight[step-4];
 if(!(Math.hypot(p.x-x,p.y-y,p.z-z)<=(step>=4?3.55:reach+.5)))return false;
 let next=step+1;
 if(cmd){
  const shift=cmd*2+2;
  next=(old&~(3<<shift))|((((old>>shift)+1)&3)<<shift);
 }else if(step>0&&step<4&&!nurseryOpen(old,now))return false;
 const balance=p.profile.stars+(cmd?0:stars[step]);
 if(!Number.isSafeInteger(balance))return false;
 const before={nurseryLog:p.profile.nurseryLog,stars:p.profile.stars};
 Object.assign(p.profile,{nurseryLog:next,stars:balance});
 try{accounts.save();}
 catch{
  let disk;
  try{disk=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[p.profile.username];}catch{}
  if(disk?.nurseryLog!==next||disk?.stars!==balance){
   Object.assign(p.profile,before);
   return false;
  }
 }
 return true;
}
