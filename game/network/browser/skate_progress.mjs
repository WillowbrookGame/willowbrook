import {readFileSync} from 'node:fs';

// The skate park runs its physics and trick checks on the client. This owns
// persistence, scopes updates to the signed-in profile and validates the quest ladder.
export const EMPTY_SKATE={started:false,parts:0,board:'',claimed:false,lesson:false,tricks:0,certificate:false,permit:false};
const MAX_EPOCH=2147483647;
const validEpoch=x=>Number.isInteger(x)&&x>=0&&x<=MAX_EPOCH;
const bools=['started','claimed','lesson','certificate','permit'];
const validProgress=p=>p&&typeof p==='object'&&!Array.isArray(p)
 &&bools.every(k=>typeof p[k]==='boolean')
 &&Number.isInteger(p.parts)&&p.parts>=0&&p.parts<=7
 &&Number.isInteger(p.tricks)&&p.tricks>=0&&p.tricks<=511
 &&(p.board===''||(p.board==='maple_starter'&&p.parts===7))
 &&(p.started||p.parts===0)&&(!p.claimed||p.board==='maple_starter')
 &&(!p.lesson||p.claimed)&&(p.lesson||p.tricks===0)
 &&(!p.certificate||p.tricks===511)&&(!p.permit||p.certificate);
const fixed=p=>Object.fromEntries(Object.keys(EMPTY_SKATE).map(k=>[k,p[k]]));
function join(a,b){
 return {started:a.started||b.started,parts:a.parts|b.parts,board:a.board||b.board,
  claimed:a.claimed||b.claimed,lesson:a.lesson||b.lesson,tricks:a.tricks|b.tricks,
  certificate:a.certificate||b.certificate,permit:a.permit||b.permit};
}

export function createSkateProgress(store){
 function snapshot(profile){
  const raw=profile.skateQuest;
  if(raw===undefined)return {epoch:0,progress:{...EMPTY_SKATE}};
  if(!validEpoch(raw?.epoch)||!validProgress(raw?.progress))
   return null; // Preserve unrecognized on-disk data instead of overwriting it.
  return {epoch:raw.epoch,progress:fixed(raw.progress)};
 }
 function apply(profile,m){
  if(m.operation!=='sync'||!validEpoch(m.epoch)||!validProgress(m.skate))
   return {ok:false,text:'Invalid skate progress.'};
  const old=snapshot(profile);
  if(!old)return {ok:false,text:'Skate progress is unavailable.'};
  if(old.epoch!==m.epoch)return {ok:false,text:'Skate progress changed; use the account save.'};
  const next={epoch:old.epoch,progress:join(old.progress,m.skate)};
  if(JSON.stringify(old)===JSON.stringify(next))return {ok:true};
  const previous=profile.skateQuest;
  profile.skateQuest=next;
  try{store.save();return {ok:true};}
  catch{
   // The payload may have committed even if creating a later backup failed.
   try{
    const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username]?.skateQuest;
    if(JSON.stringify(saved)===JSON.stringify(next))return {ok:true};
   }catch{}
   if(previous===undefined)delete profile.skateQuest;
   else profile.skateQuest=previous;
   return {ok:false,text:'Could not save skate progress. It will retry.'};
  }
 }
 return {snapshot,apply};
}
