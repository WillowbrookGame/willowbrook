import {readFileSync} from 'node:fs';

const route=JSON.parse(readFileSync(new URL('./reef_survey.json',import.meta.url),'utf8'));
const near=(p,[x,y,z],radius)=>Math.hypot(p.x-x,p.y-y,p.z-z)<=radius;
const fail=text=>({ok:false,text});
const success={ok:true,text:''};

// The count determines the rotation and every item in the tank. Negative shots
// means no assignment selected. Bits 1 and 2 are the two freshly framed photos.
export function surveySnapshot(profile){
 const s=profile.reefSurvey;
 if(s===undefined)return {done:0,shots:-1};
 if(!Number.isSafeInteger(s?.done)||s.done<0||s.done>1e9||!Number.isInteger(s.shots)||s.shots< -1||s.shots>3)return null;
 return {done:s.done,shots:s.shots};
}

export function surveyRequest(store,photos,p,m,now){
 const {profile}=p;
 const s=surveySnapshot(profile);
 if(!s||!Number.isSafeInteger(m.round)||m.round<1||typeof m.subject!=='string'||
    Object.keys(m).some(k=>!['type','action','subject','round','requestId'].includes(k)))return fail('Check your photo assignment.');
 const {done,shots}=s;
 if(m.subject==='claim'&&m.round===done)return success;
 if(m.round!==done+1||done>=1e9)return fail('This assignment has changed.');
 const fish=route.fish[done%route.fish.length];
 const site=route.sites[(done+Math.floor(done/route.fish.length))%route.sites.length];
 const fresh=now-p.updated<=2500&&p.updated<=now;
 const next={...s};
 const patch={reefSurvey:next};
 if(m.subject==='start'||m.subject==='claim'){
  if(m.subject==='start'&&shots!==-1)return success;
  if(!fresh||p.zone!=='dive_shop')return fail('Visit the Dive Shop first.');
  if(m.subject==='claim'){
   if(shots!==3)return fail('Take both photos first.');
   if(!Number.isSafeInteger(profile.stars+route.stars))return fail('Could not add Stars.');
   next.done++;
   next.shots=-1;
   patch.stars=profile.stars+route.stars;
  }else next.shots=0;
 }else{
  const bit=m.subject===fish.id?1:m.subject===site.id?2:0;
  if(!bit||shots===-1)return fail('Check the subjects on your assignment.');
  if(shots&bit)return success;
  if(!fresh||p.zone!=='reef'||!near(p,bit===1?fish.at:site.at,bit===1?16:19))
   return fail('Swim closer and try that shot again.');
  next.shots|=bit;
  if(bit===1){
   const book=photos.snapshot(profile);
   if(!book.includes(fish.id))patch.reefPhotos=[...book,fish.id];
  }
 }
 const old=Object.fromEntries(Object.keys(patch).map(k=>[k,profile[k]]));
 Object.assign(profile,patch);
 try{store.save();}
 catch{
  let disk;
  try{disk=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];}catch{}
  if(!Object.keys(patch).every(k=>JSON.stringify(disk?.[k])===JSON.stringify(patch[k]))){
   for(const [k,v] of Object.entries(old))if(v===undefined)delete profile[k];else profile[k]=v;
   return fail('Could not save. Please try again.');
  }
 }
 return success;
}
