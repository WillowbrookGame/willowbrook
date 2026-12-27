import {readFileSync} from 'node:fs';
import {outfit} from './rapids.mjs';

// Only personal progress from client-simulated activities. Currency, purchases,
// rescue counts and licenses never come from a device save.
const sections=['climb','backpack','snowbell','raft'];
const samples=['field_notebook','garden_seeds'];
const gear=['jetpack','hang_glider'];
const integer=(n,max)=>Number.isSafeInteger(n)&&n>=0&&n<=max;
const object=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
const keys=(x,fields)=>object(x)&&Object.keys(x).length===fields.length&&fields.every(k=>Object.hasOwn(x,k));
const list=(a,n,valid)=>Array.isArray(a)&&a.length===n&&a.every(valid);
const equal=(a,b)=>JSON.stringify(a)===JSON.stringify(b);

function valid(section,v){
 switch(section){
  case 'climb': return integer(v,50);
  case 'raft': return integer(v,80);
  case 'backpack':
   return keys(v,['collected','selected'])&&Array.isArray(v.collected)&&v.collected.length<=2&&
    v.collected.every(id=>samples.includes(id))&&new Set(v.collected).size===v.collected.length&&
    (v.selected===''||v.collected.includes(v.selected)||gear.includes(v.selected));
  case 'snowbell':
   return keys(v,['kit','gas','fx_off','music_off','level','badges','records','cups','medals'])&&integer(v.kit,80)&&
    typeof v.fx_off==='boolean'&&typeof v.music_off==='boolean'&&typeof v.gas==='boolean'&&integer(v.level,2)&&integer(v.badges,15)&&integer(v.cups,2147483647)&&
    list(v.records,4,n=>Number.isFinite(n)&&n>=0&&n<=86400)&&
    list(v.medals,3,n=>integer(n,v.cups))&&v.medals.reduce((a,b)=>a+b,0)<=v.cups&&
    [1,3,9,27].every((f,i)=>Math.floor(v.kit/f)%3!==2||(v.badges&(1<<i)));
  default: return false;
 }
}

export function activitySnapshot(profile){
 const raw=profile.activitySaves;
 if(raw===undefined)return {};
 // Preserve an unreadable or newer-format record, even on later requests.
 if(!object(raw)||!Object.keys(raw).every(k=>valid(k,raw[k])))return null;
 return raw;
}

function merge(profile,key,old,v){
 if(key==='climb')return Math.max(old??0,v);
 if(key==='raft')return outfit(profile,v).kit;
 if(key==='backpack'){
  const collected=samples.filter(id=>v.collected.includes(id)||old?.collected.includes(id));
  const owned=Array.isArray(profile.flightGear)&&profile.flightGear.includes(v.selected);
  const selected=collected.includes(v.selected)||(gear.includes(v.selected)&&owned)?v.selected:'';
  return {collected,selected};
 }
 if(!old)return v;
 // Records and unlocks cannot go backwards on a retry. Store the cup totals
 // together so resending a result never awards a second medal.
 const newer=v.cups>old.cups&&v.medals.every((n,i)=>n>=old.medals[i]);
 return {...v,badges:old.badges|v.badges,cups:newer?v.cups:old.cups,medals:newer?v.medals:old.medals,
  records:v.records.map((n,i)=>n&&old.records[i]?Math.min(n,old.records[i]):n||old.records[i])};
}

export function saveActivity(store,profile,m){
 const {section,value,operation}=m;
 const before=activitySnapshot(profile);
 // The optional replay position is a zero-based stage entrance. Keep the
 // original numeric unlock separate so replaying never loses a gold flag.
 const fields=['type','action','requestId','operation','section','value'];
 const moving=Object.hasOwn(m,'climbStart');
 if(moving){
  const n=m.climbStart;
  if(section!=='climb'||operation!=='update'||!integer(value,50)||!integer(n,47)||(n>3&&(n-3)%4!==0)||n>value)
   return {ok:false,retry:false};
  fields.push('climbStart');
 }
 if(!before||!sections.includes(section)||!['import','update'].includes(operation)||
    !valid(section,value)||!keys(m,fields))
  return {ok:false,retry:false};
 // An old browser may still have its original file. Never let it replace a
 // section that has already been saved on the account.
 if(operation==='import'&&Object.hasOwn(before,section))return {ok:true,retry:false};
 const next={...before,[section]:merge(profile,section,before[section],value)};
 const previousStart=profile.climbStart;
 if(equal(before,next)&&(!moving||m.climbStart===previousStart))return {ok:true,retry:false};
 const previous=profile.activitySaves;
 profile.activitySaves=next;
 if(moving)profile.climbStart=m.climbStart;
 try{store.save();}
 catch{
  // A backup may fail after the atomic account write was committed.
  let disk;
  try{disk=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];}catch{}
  if(!equal(next,disk?.activitySaves)||(moving&&disk?.climbStart!==m.climbStart)){
   if(previous===undefined)delete profile.activitySaves;
   else profile.activitySaves=previous;
   if(previousStart===undefined)delete profile.climbStart;
   else profile.climbStart=previousStart;
   return {ok:false,retry:true};
  }
 }
 return {ok:true,retry:false};
}
