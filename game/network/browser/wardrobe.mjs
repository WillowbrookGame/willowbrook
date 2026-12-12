import {readFileSync} from 'node:fs';
import catalog from './fashion.json' with {type:'json'};

// One character per slot (outfit, shoes, hat, bag, cut, glasses). A dash follows
// that character's original kit without unlocking it on other characters.
const original='-----';
const token=/^[A-Za-z0-9_-]{8,64}$/;
const reject=error=>({error});
const prices=new Map();
for(const [slot,options] of catalog.items.entries())
 for(const [index,[,price]] of options.entries())prices.set(''+slot+index,price);
const validStyle=(s,owned)=>typeof s==='string'&&(s.length===5||s.length===catalog.slots.length)&&[...s].every((v,i)=>
 v==='-'||prices.get(i+v)===0||prices.has(i+v)&&Object.hasOwn(owned,i+v));

function read(p){
 if(p.wardrobe===undefined)return {style:original,purchases:{},revision:0};
 const w=p.wardrobe;
 if(!w||!Number.isSafeInteger(w.revision)||w.revision<0||!w.purchases||typeof w.purchases!=='object'||Array.isArray(w.purchases))return null;
 if(!validStyle(w.style,w.purchases)||!Object.entries(w.purchases).every(([k,v])=>prices.get(k)>0&&typeof v==='string'&&token.test(v)))return null;
 return w;
}

export function wearing(p){
 const style=p.wardrobe?.style;
 return style&&style!==original&&read(p)?{style}:{};
}

export function wardrobeSnapshot(p){
 const w=read(p);
 return w?{character:p.character,style:w.style,owned:Object.keys(w.purchases),revision:w.revision}:{unavailable:true};
}

export function changeWardrobe(store,p,m,now){
 const profile=p.profile, current=read(profile);
 if(!current)return reject('Wardrobe unavailable. Your saved items have been left alone.');
 if(typeof m.requestId!=='string'||!token.test(m.requestId))return reject('Try again.');
 const atHome=p.zone==='private'&&p.petHome?.inRoom&&store.state.homes[p.petHome.plot]?.owner===profile.id;
 const [x,z]=catalog.stall;
 const atShop=p.zone==='town'&&p.grounded&&Math.abs(p.y)<1.25&&now-p.updated<=2500&&
  p.carId==null&&!p.vehicleSeat&&!p.skate&&Math.hypot(p.x-x,p.z-z)<=catalog.radius;
 const fields=(...keys)=>Object.keys(m).every(k=>['type','action','operation','requestId',...keys].includes(k));
 const next=structuredClone(current);
 let cost=0,character=profile.character;
 if(m.operation==='buy'){
  if(!atShop||!fields('item')||!prices.get(m.item))return reject('Choose an item at the Town clothes stall.');
  const prior=Object.entries(current.purchases).find(([,id])=>id===m.requestId);
  if(prior&&prior[0]!==m.item)return reject('That receipt belongs to a different item.');
  if(Object.hasOwn(current.purchases,m.item))return {text:'Already yours. No Stars spent.'};
  cost=prices.get(m.item);
  if(profile.stars<cost)return reject('Earn a few more Stars first.');
  next.purchases[m.item]=m.requestId;
 }else if(m.operation==='wear'){
  if(!fields('style','character','revision')||(!atHome&&!atShop))return reject('Visit your wardrobe or the Town stall.');
  if(m.character!==profile.character&&(!atHome||!catalog.characters.includes(m.character)))return reject('Change characters at home.');
  if(!validStyle(m.style,current.purchases))return reject('Choose items you own.');
  if(current.style===m.style&&m.character===profile.character)return {text:'Already wearing this look.'};
  if(m.revision!==current.revision)return reject('Your wardrobe changed. Try again.');
  next.style=m.style;
  character=m.character;
 }else return reject('Choose a wardrobe action.');
 next.revision++;
 const before={stars:profile.stars,character:profile.character,wardrobe:profile.wardrobe,presentation:profile.presentation};
 const update={stars:profile.stars-cost,character,wardrobe:next};
 if(character!==profile.character)update.presentation=character.startsWith('female-')?'feminine':'classic';
 Object.assign(profile,update);
 try{store.save();}
 catch{
  // The atomic rename can succeed before the daily backup fails.
  let committed=false;
  try{
   const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];
   committed=saved.id===profile.id&&Object.keys(update).every(k=>JSON.stringify(saved[k])===JSON.stringify(update[k]));
  }catch{}
  if(!committed){
   Object.assign(profile,before);
   if(before.wardrobe===undefined)delete profile.wardrobe;
   return reject('Could not save. Try again.');
  }
 }
 return {text:cost?'Yours to keep! Tap Wear to put it on.':'Look saved!'};
}
