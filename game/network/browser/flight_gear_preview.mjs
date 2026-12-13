import {readFileSync} from 'node:fs';

export const prices=Object.freeze({hang_glider:60,jetpack:120});
const allowed=new Set(['type','action','item','gliderLicensed','jetpackLicensed']);
const denied=error=>({error});

export function createPreviewFlightGear(store){
 function snapshot(profile){
  return Object.keys(prices).filter(item=>Array.isArray(profile?.flightGear)&&profile.flightGear.includes(item));
 }
 function purchase(p,m,now=Date.now()){
  const profile=p.profile;
  if(!profile||profile.disabled||profile.mustChangePassword||store.state.profiles[profile.username]!==profile)
   return denied('Sign in first.');
  if(typeof m.item!=='string'||!Object.hasOwn(prices,m.item)||Object.keys(m).some(k=>!allowed.has(k))||
   typeof m.gliderLicensed!=='boolean'||typeof m.jetpackLicensed!=='boolean')
   return denied('Choose an offered flight item.');
  if(p.zone!=='store'||!p.grounded||![p.x,p.y,p.z,p.updated].every(Number.isFinite)||
   Math.abs(p.y)>1.25||now-p.updated>2500||p.updated>now||p.z<=-4.60||Math.hypot(p.x,p.z+5.05)>4.75)
   return denied('Speak to the shopkeeper at the General Store counter first.');
  // Existing Skyhill/Academy licenses are local progression, including solo play.
  // The client attests to course completion, but all prices and Stars are server-owned.
  if(!m.gliderLicensed||(m.item==='jetpack'&&!m.jetpackLicensed))
   return denied(m.item==='jetpack'?'Earn your jetpack license first.':'Earn your hang-glider license first.');
  const name=m.item==='jetpack'?'Jetpack':'Hang Glider';
  if(snapshot(profile).includes(m.item))return {text:name+' is already in your backpack.'};
  const cost=prices[m.item];
  if(!Number.isSafeInteger(profile.stars)||profile.stars<cost)return denied('You need '+cost+' stars.');
  const before=profile.stars,oldGear=profile.flightGear;
  profile.stars-=cost;
  profile.flightGear=[...snapshot(profile),m.item];
  try{store.save();}
  catch{
   let saved;
   try{saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];}catch{}
   if(saved?.stars!==profile.stars||!snapshot(saved).includes(m.item)){
    profile.stars=before;
    if(oldGear===undefined)delete profile.flightGear;
    else profile.flightGear=oldGear;
    return denied('Could not save your purchase. No stars were spent.');
   }
  }
  return {text:name+' added to your backpack.'};
 }
 return {snapshot,purchase};
}
