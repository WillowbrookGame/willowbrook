import {readFileSync} from 'node:fs';
import catalog from './fashion.json' with {type:'json'};

// Preview economy only. Keep history independent of today's price.
export const PREVIEW_CHARACTER_CHANGE_PRICE=50;
const token=/^[A-Za-z0-9_-]{8,64}$/;
// Canonical choices are all distinct. Only original saved alternate IDs
// resolve as aliases; two kids sharing an animation rig are not equal.
const canonical=id=>catalog.characters.includes(id)?id:catalog.characters[catalog.roster.findIndex(ids=>ids.includes(id))]??id;
const sameKid=(a,b)=>canonical(a)===canonical(b);
const allowedFields=(m,extra)=>Object.keys(m).every(k=>['type','action','operation','requestId',...extra].includes(k));
const reject=(error,choice=null)=>({error,choice});
const own=(o,k)=>Object.hasOwn(o,k);

function stateFor(profile){
 if(!own(profile,'avatarChange'))return {revision:0,receipt:null};
 const state=profile.avatarChange,r=state?.receipt;
 if(!state||!Number.isSafeInteger(state.revision)||state.revision<1||state.revision>=Number.MAX_SAFE_INTEGER||
   !r||typeof r.requestId!=='string'||!token.test(r.requestId)||!catalog.characters.includes(r.character)||
   !(catalog.characters.includes(r.from)||catalog.roster.some(ids=>ids.includes(r.from)))||sameKid(r.from,r.character)||
   !Number.isSafeInteger(r.price)||r.price<0)return null;
 return state;
}
function quote(profile,state){
 return {character:profile.character,price:state.revision>0?PREVIEW_CHARACTER_CHANGE_PRICE:0,revision:state.revision};
}

export function changeAvatarAtMayor(store,peer,m,now,atCityHallCounter){
 const profile=peer.profile;
 if(!profile||store.state.profiles[profile.username]!==profile||profile.disabled||profile.mustChangePassword||
   !atCityHallCounter(peer,now))return reject('Talk to the Mayor at the City Hall counter first.');
 const state=stateFor(profile);
 if(!state)return reject('Your character change record is unavailable. Nothing changed.');
 const choice=quote(profile,state);
 if(typeof m.requestId!=='string'||!token.test(m.requestId))return reject('Please try again.',choice);
 if(m.operation==='quote'&&allowedFields(m,[]))return {choice,text:'Choose a character to preview.'};
 if(m.operation!=='confirm'||!allowedFields(m,['character','expectedCharacter','revision','expectedPrice'])||
   !catalog.characters.includes(m.character)||typeof m.expectedCharacter!=='string'||
   !Number.isSafeInteger(m.revision)||!Number.isSafeInteger(m.expectedPrice))
  return reject('Choose a character from the City Hall portraits.',choice);

 // A lost reply can be replayed without spending twice. An older receipt
 // cannot be reused after another change, even after a cycle back to the same kid.
 const previousReceipt=state.receipt;
 if(previousReceipt?.requestId===m.requestId){
  if(previousReceipt.character!==m.character||previousReceipt.from!==m.expectedCharacter||
    state.revision!==m.revision+1||previousReceipt.price!==m.expectedPrice)
   return reject('That request was already used for a different choice.',choice);
  return {choice,text:'That change was already saved.'};
 }
 if(m.revision!==state.revision||m.expectedCharacter!==choice.character)
  return reject('Your character already changed. Check the current character and try again.',choice);
 if(sameKid(m.character,choice.character))return {choice,text:'You already play as this character. No Stars spent.'};
 if(m.expectedPrice!==choice.price)return reject('The price changed. Check it and confirm again.',choice);
 if(!Number.isSafeInteger(profile.stars)||profile.stars<choice.price)
  return reject('Earn more Stars before changing characters.',choice);

 const current={character:profile.character,stars:profile.stars,avatarChange:profile.avatarChange};
 const next={revision:state.revision+1,receipt:{requestId:m.requestId,character:m.character,from:current.character,price:choice.price}};
 profile.character=m.character;
 profile.stars-=choice.price;
 profile.avatarChange=next;
 try{store.save();}
 catch{
  // The final rename can succeed even if post-save backup generation fails.
  let committed=false;
  try{
   const onDisk=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];
   committed=onDisk.id===profile.id&&onDisk.stars===profile.stars&&
    onDisk.character===m.character&&JSON.stringify(onDisk.avatarChange)===JSON.stringify(next);
  }catch{}
  if(!committed){
   Object.assign(profile,current);
   if(current.avatarChange===undefined)delete profile.avatarChange;
   return reject('Could not save. No Stars spent and no character changed.',choice);
  }
 }
 return {choice:quote(profile,next),text:choice.price?'Character changed. '+choice.price+' Stars spent.':'Character changed for free.'};
}
