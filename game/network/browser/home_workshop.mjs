// Only completed wallpaper and furniture changes are saved. No client-supplied prices.
import paperCatalog from './wallpaper_catalog.json' with {type:'json'};
const starter=Object.freeze({wardrobe:1,aquarium:1,sofa:1,chair:2,table:1,bed:1,lamp:1,plant:1,books:1,rug:1});
const known=k=>typeof k==='string'&&Object.hasOwn(paperCatalog,k);
export function workshopSnapshot(profile){
 const saved=profile?.roomWorkshop;
 const owned=Object.keys(paperCatalog).filter(k=>k==='linen'||(Array.isArray(saved?.owned)&&saved.owned.includes(k)));
 const walls=[0,1,2].map(i=>owned.includes(saved?.walls?.[i])?saved.walls[i]:'linen');
 return {kit:saved?.kit===true,owned,walls};
}

export function workshopChange(store,profile,home,m,room,atomic){
 const kit=m.operation==='unpack',buy=m.operation==='paperBuy';
 if(!kit&&!buy&&m.operation!=='paperApply')return {error:'Choose a workshop action.'};
 const fields=kit?[]:buy?['paper']:['room','paper'];
 const keys=['type','action','operation','requestId',...fields];
 if(Object.keys(m).some(key=>!keys.includes(key))||(!kit&&(!known(m.paper)||(!buy&&m.room!==room))))
  return {error:buy?'Choose a wallpaper design from the General Store.':'Choose wallpaper for this room.'};
 const payload=JSON.stringify(buy?[m.operation,m.paper]:[m.operation,home.id,...(kit?[]:[room,m.paper])]);
 const receipt=profile.furnitureReceipts.find(r=>r.requestId===m.requestId);
 if(receipt)return receipt.payload===payload?{text:'Already saved.'}:{error:'Furniture request already used.'};
 const next=workshopSnapshot(profile);
 let cost=0;
 if(kit){
  if(next.kit)return {text:'Your welcome furniture is already unpacked.'};
  if(Object.entries(starter).some(([k,n])=>!Number.isSafeInteger((profile.furnitureInventory[k]??0)+n)))return {error:'No room left in storage.'};
  next.kit=true;
 }else if(buy){
  if(next.owned.includes(m.paper))return {text:'You already own this wallpaper.'};
  cost=paperCatalog[m.paper][1];
  if(!Number.isSafeInteger(profile.stars)||profile.stars<cost)return {error:'Earn more Stars to unlock this wallpaper.'};
  next.owned.push(m.paper);
 }else{
  if(!next.owned.includes(m.paper))return {error:'Buy this design at the General Store first.'};
  if(next.walls[room]===m.paper)return {text:'Already on your walls.'};
  next.walls[room]=m.paper;
 }
 const result=atomic(profile,buy?null:home,()=>{
  if(kit)for(const [k,n] of Object.entries(starter))profile.furnitureInventory[k]=(profile.furnitureInventory[k]??0)+n;
  profile.stars-=cost;
  profile.roomWorkshop=next;
  profile.furnitureReceipts.push({requestId:m.requestId,payload});
  store.save();
 });
 return result.error?result:{text:kit?'Welcome furniture unpacked.':buy?'Unlocked! Apply it to any room at home.':'Wallpaper saved.'};
}
