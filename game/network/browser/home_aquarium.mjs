import {lightLimit} from './dive_styles.mjs';
import {surveySnapshot} from './reef_survey.mjs';
import {gearLog,stormLog} from './reef_events.mjs';

// A visitor sees only five species counts, five ornament slots and the lamp.
// The unlocks themselves belong to the existing Dive Shop collection.
const row=(a,cap)=>Array.isArray(a)&&a.length===5&&a.every(n=>Number.isInteger(n)&&n>=0&&n<=cap);
export function tankLayout(profile,layout){
 const done=surveySnapshot(profile)?.done??0;
 const fish=Array.from({length:5},(_,i)=>Math.min(3,Math.floor((done+4-i)/5)));
 if(layout===undefined)return {fish,decor:[0,-1,1,-1,2],light:0};
 if(!layout||Object.keys(layout).length!==3||!row(layout.fish,3)||layout.fish.some((n,i)=>n>fish[i])||
    !Number.isInteger(layout.light)||layout.light<0||layout.light>lightLimit(profile)||!Array.isArray(layout.decor)||layout.decor.length!==5)return null;
 const unlocked=id=>id<3|| (id<8?done>id-3:id<12?stormLog(profile)&(1<<(id-8)):gearLog(profile)&(1<<(id-12)));
 if(!layout.decor.every((id,i,a)=>Number.isInteger(id)&&id>=-1&&id<28&&unlocked(id)&&(id===-1||a.indexOf(id)===i)))return null;
 return {fish:layout.fish.slice(),decor:layout.decor.slice(),light:layout.light};
}

export function tankDisplay(profile){
 return tankLayout(profile,profile.homeAquarium)??tankLayout(profile);
}

export function changeTank(store,profile,home,point,room,m,atomic){
 const tank=home.furniture.find(f=>f.kind==='aquarium'&&f.id===m.id);
 if(!tank||tank.room!==room||Math.hypot(point.x-room*12-tank.x,point.z-tank.z)>3)
  return {error:'Stand next to your aquarium.'};
 const layout=m.layout&&tankLayout(profile,m.layout);
 if(!layout)return {error:'Choose fish and treasures from your own collection.'};
 const payload=JSON.stringify(['aquarium',home.id,tank.id,m.expectedRevision,layout]);
 const receipt=profile.furnitureReceipts.find(r=>r.requestId===m.requestId);
 if(receipt)return receipt.payload===payload?{text:'Aquarium already saved.'}:{error:'Furniture request already used.'};
 if(m.expectedRevision!==(tank.revision??0))return {error:'Your aquarium changed. Open it again.'};
 const result=atomic(profile,home,()=>{
  profile.homeAquarium=layout;
  tank.revision=m.expectedRevision+1;
  profile.furnitureReceipts.push({requestId:m.requestId,payload});
  store.save();
 });
 return result.error?result:{text:'Aquarium saved.'};
}
