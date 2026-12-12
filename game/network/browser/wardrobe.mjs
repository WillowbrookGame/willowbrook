// The browser only proposes a catalog key or a look. The account owns all prices,
// receipts, Stars and unlocks; nothing about the wardrobe changes the character ID.
import {readFileSync} from 'node:fs';
import catalog from './fashion.json' with {type:'json'};

const original = '-----';
const token = /^[A-Za-z0-9_-]{8,64}$/;
const reject = error => ({error});
const prices = new Map();
for (const [slot,items] of catalog.items.entries())
 for (const [choice,[,price]] of items.entries()) prices.set(String(slot)+choice,price);
function originalKit(profile) {
 const index=catalog.roster.findIndex(ids=>ids.includes(profile.character));
 return catalog.defaults[index]??catalog.defaults[1];
}
function allowed(style,purchases) {
 // Five saved slots remain valid; omitted glasses follow the character's defaults.
 return typeof style==='string' && (style.length===5||style.length===catalog.slots.length) &&
  [...style].every((value,slot)=>value==='-' || prices.get(slot+value)===0 ||
    (prices.has(slot+value) && Object.hasOwn(purchases,slot+value)));
}
function read(profile) {
 const w=profile.wardrobe;
 if(w===undefined) return {style:original,purchases:{},revision:0};
 if(!w || !Number.isSafeInteger(w.revision) || w.revision<0 ||
   !w.purchases || typeof w.purchases!=='object' || Array.isArray(w.purchases)) return null;
 if(!allowed(w.style,w.purchases) || !Object.entries(w.purchases).every(([key,id])=>
   prices.has(key) && typeof id==='string' && token.test(id))) return null;
 return w;
}
export function wearing(profile) {
 const style=profile.wardrobe?.style;
 return style&&style!==original&&read(profile)?{style}:{};
}
export function wardrobeSnapshot(profile) {
 const w=read(profile);
 return w?{character:profile.character,style:w.style,owned:Object.keys(w.purchases),revision:w.revision}:{unavailable:true};
}
function atWardrobe(store,peer,now,interiorRoomAt) {
 const lease = peer.petHome, pose = lease?.furniturePose;
 if(peer.zone!=='private' || !lease?.inRoom || !pose || !Number.isSafeInteger(lease.plot) ||
   ![pose.at,pose.x,pose.y,pose.z].every(Number.isFinite) || now<pose.at || now-pose.at>2000 ||
   pose.y<-.15 || pose.y>1.3) return false;
 const home=store.state.homes[lease.plot];
 if(!home || home.id!==lease.plot || home.owner!==peer.profile.id || !Array.isArray(home.furniture)) return false;
 const room=interiorRoomAt(home.variant,pose.x,pose.z);
 return room!==null && home.furniture.some(piece=>piece.kind==='wardrobe' && (piece.room??0)===room &&
  Math.hypot(pose.x-room*12-piece.x,pose.z-piece.z)<=2.35);
}
export function atGeneralStoreCounter(peer,now) {
 // Match the existing Store furniture checkout's customer-side eligibility.
 return peer.zone==='store' && peer.grounded===true && peer.carId==null && !peer.vehicleSeat &&
  [peer.x,peer.y,peer.z,peer.updated].every(Number.isFinite) && Math.abs(peer.y)<=1.25 &&
  now>=peer.updated && now-peer.updated<=2500 && peer.z>-4.60 && Math.hypot(peer.x,peer.z+5.05)<=4.75;
}
export function changeWardrobe(store,peer,m,now,interiorRoomAt) {
 const profile=peer.profile, current=read(profile);
 if(!current || current.revision>=Number.MAX_SAFE_INTEGER) return reject('Your wardrobe is unavailable. Nothing changed.');
 if(typeof m.requestId!=='string'||!token.test(m.requestId)) return reject('Please try again.');
 const exact=(...keys)=>Object.keys(m).every(k=>['type','action','operation','requestId',...keys].includes(k));
 const next=structuredClone(current);
 let cost=0;
 if(m.operation==='buy'){
  if(!atGeneralStoreCounter(peer,now)) return reject('Talk to the General Store shopkeeper first.');
  if(!exact('item') || typeof m.item!=='string' || !prices.get(m.item)) return reject('Choose an item on the rack.');
  const prior=Object.entries(current.purchases).find(([,id])=>id===m.requestId);
  if(prior && prior[0]!==m.item) return reject('That receipt belongs to another item.');
  if(Object.hasOwn(current.purchases,m.item) || originalKit(profile)[Number(m.item[0])]===m.item[1])
   return {text:'Already in your wardrobe. No Stars spent.'};
  cost=prices.get(m.item);
  if(!Number.isSafeInteger(profile.stars) || profile.stars<cost) return reject('Earn a few more Stars first.');
  next.purchases[m.item]=m.requestId;
 }else if(m.operation==='wear'){
  if(!atWardrobe(store,peer,now,interiorRoomAt)) return reject('Stand beside your own wardrobe to change.');
  if(!exact('style','revision') || !allowed(m.style,current.purchases)) return reject('Choose pieces you own.');
  if(current.style===m.style) return {text:'You already have this on.'};
  if(m.revision!==current.revision) return reject('Your wardrobe changed. Try again.');
  next.style=m.style;
 }else return reject('Choose a wardrobe action.');
 next.revision++;
 const before={stars:profile.stars,wardrobe:profile.wardrobe};
 profile.stars-=cost;
 profile.wardrobe=next;
 try{store.save();}
 catch{
  // The final rename may have succeeded even if the daily backup failed.
  let committed=false;
  try{
   const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];
   committed=saved.id===profile.id && saved.stars===profile.stars &&
    JSON.stringify(saved.wardrobe)===JSON.stringify(next);
  }catch{}
  if(!committed){
   Object.assign(profile,before);
   if(before.wardrobe===undefined)delete profile.wardrobe;
   return reject('Could not save. Please try again.');
  }
 }
 return {text:cost?'It’s yours! Wear it at your wardrobe at home.':'Outfit saved!'};
}
