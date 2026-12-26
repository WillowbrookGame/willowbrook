import {readFileSync} from 'node:fs';

const route=JSON.parse(readFileSync(new URL('./reef_kingdom.json',import.meta.url),'utf8'));
const sites=[route.home,...route.crabs];

// Each diver can return the school and house the three crabs in any order.
export function coralRescues(profile){
 const flags=profile.coralRescues;
 return Number.isInteger(flags)&&flags>=0&&flags<16?flags:0;
}

export function finishCoralRescue(accounts,p,site,now){
 if(p.zone!=='reef'||!Number.isInteger(site)||site<0||site>=sites.length)return false;
 const previous=coralRescues(p.profile);
 const next=previous|(1<<site);
 if(previous===next)return true;
 const [x,y,z]=sites[site];
 // A herder stays several metres behind the school. A shell is handed over up close.
 if(!(now-p.updated<=2500&&Math.hypot(x-p.x,y-p.y,z-p.z)<=(site===0?9.5:3.9)))return false;
 p.profile.coralRescues=next;
 try{accounts.save();return true;}
 catch{
  // The backup may fail after the profile itself was committed.
  try{
   const saved=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[p.profile.username];
   if(saved?.coralRescues===next)return true;
  }catch{}
  p.profile.coralRescues=previous;
  return false;
 }
}
