import {readFileSync} from 'node:fs';

export const prices=Object.freeze({hang_glider:60,jetpack:120});
const allowed=new Set(['type','action','item','gliderLicensed','jetpackLicensed']);
const denied=error=>({error});
const lessons=Object.freeze({skyhill:3,jetpack:6});
function readLicense(raw,limit){
 const passed=raw?.passed,licensed=raw?.licensed;
 return raw&&typeof raw==='object'&&!Array.isArray(raw)&&Object.keys(raw).length===2&&
  Number.isInteger(passed)&&passed>=0&&passed<=limit&&typeof licensed==='boolean'&&(!licensed||passed===limit)
  ?{passed,licensed}:null;
}
const completed=limit=>({passed:limit,licensed:true});

export function createPreviewFlightGear(store){
 function snapshot(profile){
  return Object.keys(prices).filter(item=>Array.isArray(profile?.flightGear)&&profile.flightGear.includes(item));
 }
 function licenses(profile){
  const gear=snapshot(profile);
  return Object.fromEntries(Object.entries(lessons).map(([course,limit])=>[
   course,(gear.includes('jetpack')||(course==='skyhill'&&gear.includes('hang_glider')))
    ?completed(limit):readLicense(profile?.flightLicenses?.[course],limit)??{passed:0,licensed:false}
  ]));
 }
 function sync(p,m){
  const profile=p.profile;
  if(!profile||profile.disabled||profile.mustChangePassword||store.state.profiles[profile.username]!==profile)
   return denied('Sign in first.');
  const course=m.course;
  if(typeof course!=='string'||!Object.hasOwn(lessons,course)||Object.keys(m).some(k=>!['type','action','course','progress'].includes(k)))
   return denied('Unknown flight course.');
  const next=readLicense(m.progress,lessons[course]);
  if(!next)return denied('Invalid flight progress.');
  // The courses are played locally, including offline. Accept only this
  // account's monotonic course record: no gear, currency or rewards are granted.
  const current=licenses(profile);
  const old=current[course];
  if(next.passed<old.passed||(next.passed===old.passed&&(!next.licensed||old.licensed)))return {};
  if(course==='jetpack'&&!current.skyhill.licensed)return denied('Earn your hang-glider license first.');
  const prior=profile.flightLicenses;
  current[course]=next;
  profile.flightLicenses=current;
  try{store.save();}
  catch{
   let saved;
   try{saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];}catch{}
   if(JSON.stringify(saved?.flightLicenses?.[course])!==JSON.stringify(next)){
    if(prior===undefined)delete profile.flightLicenses;
    else profile.flightLicenses=prior;
    return denied('Flight progress could not be saved. Try again.');
   }
  }
  return {};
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
  // Keep compatibility with an older cached client during upgrades.
  // Current clients sync progress separately; prices and Stars stay server-owned.
  const flight=licenses(profile);
  if((!flight.skyhill.licensed&&!m.gliderLicensed)||(m.item==='jetpack'&&!flight.jetpack.licensed&&!m.jetpackLicensed))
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
 return {snapshot,purchase,licenses,sync};
}
