import {readFileSync} from 'node:fs';

const {sites,reach}=JSON.parse(readFileSync(new URL('./reef_city.json',import.meta.url)));
const LIT=1<<18;
export function cityLog(profile){
 const n=profile.cityLog;
 return Number.isInteger(n)&&n>=0&&n<=LIT?n:0;
}

function awards(state){
 if(state===LIT)return 15;
 let mask=0;
 for(let i=0;i<3;i++){
  const n=state>>(i*6),[outer,inner]=sites[i].start;
  if(((outer+n)&7)===0&&((inner+(n>>3))&7)===0)mask|=1<<i;
 }
 return mask;
}
export const cityPrizes=profile=>awards(cityLog(profile));

export function turnSeal(accounts,p,m,now){
 const old=cityLog(p.profile),i=m.site;
 if(p.zone!=='reef'||p.seaScooter||old===LIT||m.previous!==old||!(now-p.updated<=2500)||
    (p.profile.cityLog!=null&&p.profile.cityLog!==old)||!Number.isInteger(i)||i<0||i>=sites.length||
    ![0,1].includes(m.button))return false;
 const site=sites[i],[x,y,z]=site.at,mask=awards(old);
 if(!(Math.hypot(p.x-x,p.y-y,p.z-z)<=reach+.55)||(mask&(1<<i)))return false;
 let next=LIT;
 if(i===3){
  if(mask!==7||m.button!==1)return false;
 }else{
  const [a,b]=m.button?site.inner:site.outer;
  const shift=i*6,raw=old>>shift;
  const pair=((raw+a)&7)|((((raw>>3)+b)&7)<<3);
  next=(old&~(63<<shift))|(pair<<shift);
 }
 const stars=p.profile.stars+(awards(next)!==mask?site.stars:0);
 if(!Number.isSafeInteger(stars))return false;
 const previous={cityLog:p.profile.cityLog,stars:p.profile.stars};
 Object.assign(p.profile,{cityLog:next,stars});
 try{accounts.save();}
 catch{
  let disk;
  try{disk=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[p.profile.username];}catch{}
  if(disk?.cityLog!==next||disk?.stars!==stars){
   Object.assign(p.profile,previous);
   return false;
  }
 }
 return true;
}
