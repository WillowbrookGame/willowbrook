import {readFileSync} from 'node:fs';

const rules=JSON.parse(readFileSync(new URL('./reef_canyon.json',import.meta.url)));
const {sites,radii}=rules;

// Low three bits are the next rescue site. The other three are independent finds.
export function canyonLog(profile){
 const n=profile.canyonLog??0;
 return Number.isInteger(n)&&n>=0&&n<=63&&(n<8||(n&7)===7)?n:0;
}
export function canyonPrizes(profile){
 const log=canyonLog(profile);
 return (log&7)===7?1|(log>>2&14):0;
}
function near(p,site){
 const [x,y,z]=sites[site];
 return Math.hypot(x-p.x,y-p.y,z-p.z)<=radii[site]+.65;
}
export function observeCanyon(p,now){
 const site=canyonLog(p.profile)&7;
 if(p.zone!=='reef'||p.seaScooter||site>2||!near(p,site)){
  delete p.canyonVisit;
 }else if(p.canyonVisit?.site!==site) p.canyonVisit={site,since:now};
}

// The client performs the timing puzzle, never supplies an unlock or Star count.
export function visitCanyon(accounts,p,site,now){
 if(p.zone!=='reef'||!Number.isInteger(site)||site<0||site>=sites.length)return false;
 const old=canyonLog(p.profile),step=old&7;
 if(p.profile.canyonLog!=null&&p.profile.canyonLog!==old)return false;
 const find=site>=7,bit=find?1<<(site-4):0;
 if(find?old&bit:step>site)return true;
 if((find?step!==7:step!==site)||!(now-p.updated<=2500)||!near(p,site))return false;
 if(find?p.seaScooter!=='echo':p.seaScooter)return false;
 if(site<3&&(p.canyonVisit?.site!==site||now-p.canyonVisit.since<650))return false;
 const next=find?old|bit:old+1;
 const reward=find?rules.relicStars+(next===63?rules.setBonus:0):next===7?rules.rescueStars:0;
 const stars=p.profile.stars+reward;
 if(!Number.isSafeInteger(stars))return false;
 const before={canyonLog:p.profile.canyonLog,stars:p.profile.stars};
 Object.assign(p.profile,{canyonLog:next,stars});
 try{accounts.save();}
 catch{
  let disk;
  try{disk=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[p.profile.username];}catch{}
  if(disk?.canyonLog!==next||disk?.stars!==stars){
   Object.assign(p.profile,before);
   return false;
  }
 }
 delete p.canyonVisit;
 return true;
}
