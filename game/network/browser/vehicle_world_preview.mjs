import {connected,acrossLane,worldPoint,otherSide,streetX,addressX,streetZ,addressZ,loopCenter,loopDepth,publicBlock,streetCount,readyIndex,readyFrom,roadCount,catalogBlock} from './cedar_lane.mjs';
import {carLot} from './standalone-runtime/public/car-economy.js';

import {readFileSync} from 'node:fs';
import {isOpenNeighborhood} from './housing_addresses.mjs';

const BAY=[[-22,3.5],[-20,3.5],[-18,3.5]];
const ROAD_Z=[-36,-12,12,36], ROAD_X=[-72,-36,0,36,72];
const layout=JSON.parse(readFileSync(new URL('../../vehicles/side_driveways.json',import.meta.url),'utf8'));
const PLOT_ROWS=Object.freeze([-1,1].flatMap(side=>layout.rows.map(row=>Object.freeze({
 side,row,houseX:side*layout.houseCenterX,x:side*(layout.houseCenterX+layout.sideOffsetX),z:row+layout.parkZ,yaw:Math.PI
}))));
export const driveways=PLOT_ROWS;
const SLOT='previewVehicleParkingV1';
const clamp=(v,a,b)=>Math.max(a,Math.min(v,b));
const wrap=v=>Math.atan2(Math.sin(v),Math.cos(v));
const distance=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
const OVER=0.12, TIMEOUT=500;
const coast=(v,n)=>Math.sign(v)*Math.max(0,Math.abs(v)-n);
const atBay=(x,z)=>(x>=-25&&x<=-15&&z>=0.5&&z<=5.5)||(x>=-23&&x<=-17&&z>=5&&z<=9);
export const drivewayPlot=(x,z)=>PLOT_ROWS.findIndex(d=>Math.abs(x-d.x)<=layout.width*0.5&&z>=d.row+layout.rowStartZ&&z<=d.row+layout.rowEndZ);
const formerPad=(x,z,d)=>!!d&&Math.abs(x-d.side*layout.oldCenterX)<=layout.oldHalfX&&Math.abs(z-d.row-layout.oldZ)<=layout.oldHalfZ;
const formerEastPad=(at,d)=>d?.side===1&&Math.abs(at.x-layout.formerEastX)<=layout.width*.5&&at.z>=d.row+layout.rowStartZ&&at.z<d.row+layout.roadZ-layout.roadHalfWidth;
const sameArea=(a,b)=>a.zone===b.zone&&(a.zone!=='neighborhood'||a.housingBlock===b.housingBlock);
export function neighborhoodDriveway(lot,block){
 if(!Number.isInteger(lot)||lot<0||lot>7)return null;
 const side=lot<4?-1:1;
 return {x:[-27,-9,9,27][lot%4]+6.9,z:side*10.6,yaw:side<0?0:Math.PI,zone:'neighborhood',housingBlock:block};
}
const lanes=Array.from({length:8},(_,lot)=>neighborhoodDriveway(lot,0));
function throughGround(x,z,connectedStreet=false){
 if(!Number.isFinite(x)||!Number.isFinite(z))return false;
 // Match the connected or standalone turnaround and keep the car out of
 // the island. The main street opens directly into the ring from the east.
 const centre=connectedStreet?-46:-34;
 const radius=Math.hypot(x-centre,z);
 return (x>=centre+4.15&&x<=(connectedStreet?65:41)&&Math.abs(z)<=3.6)||(radius>=4.05&&radius<=7.78);
}
export function neighborhoodVehicleGround(x,z){
 return throughGround(x,z)||lanes.some(l=>Math.sign(l.z)===Math.sign(z)&&Math.abs(z)>=3.0&&Math.abs(z)<=13.35&&Math.abs(x-l.x)<=(Math.abs(z)<6.1?2.9:2.03));
}
// Tangent points at -52 and +42 leave room for the full width of every apron.
export function loopGround(x,z,built=true){
 const depth=Math.abs(loopDepth(z));
 const dx=Math.abs(streetX(x)+5)-47,dz=depth-3;
 const radius=Math.hypot(Math.max(dx,0),Math.max(dz,0))+Math.min(Math.max(dx,dz),0);
 if(Math.abs(radius-9)<=2.65)return true;
 return built&&lanes.some(l=>Math.sign(l.z)===Math.sign(z)&&depth>=12&&depth<=25.35&&
  Math.abs(streetX(x)-streetX(l.x))<=(depth<18?2.7:2.03));
}
function connector(area,x,z){
 const s=Math.sign(loopCenter(area.housingBlock));
 const depth=streetZ(area,x,z)*s;
 return depth>=-8.5&&depth<=46&&Math.abs(streetX(x)+8)<=2.65;
}
const samePose=(a,b)=>!!a&&!!b&&['x','z','yaw'].every(k=>a[k]===b[k]);
function clearOfHomes(c,x,z,yaw){
 const width=c.kind==='car'?.98:.27,length=c.kind==='car'?1.84:.61;
 const cw=Math.abs(Math.cos(yaw)),sw=Math.abs(Math.sin(yaw));
 const hx=width*cw+length*sw,hz=length*cw+width*sw;
 return !PLOT_ROWS.some(d=>Math.abs(x-d.houseX)<layout.familyWidth/2+hx&&z+hz>d.row+layout.houseFrontZ-layout.familyDepth&&z-hz<d.row+layout.houseFrontZ);
}
const pose=(x,z,yaw)=>({x,z,yaw});
export function validVehicleGround(x,z){
 if(!Number.isFinite(x)||!Number.isFinite(z))return false;
 if(atBay(x,z)||drivewayPlot(x,z)>=0||ROAD_Z.some(row=>Math.abs(z-row)<=3.6&&Math.abs(x)<=76.2))return true;
 return ROAD_X.some(col=>Math.abs(x-col)<=4.2&&ROAD_Z.some(row=>Math.abs(z-row)<=4.2)||Math.abs(x-col)<=3.6&&Math.abs(z)<=40.2);
}

export function createVehicleWorld(store,online,playing=()=>false,legacyValid=()=>false,neighborhoods=false){
 const validBlock=block=>neighborhoods&&isOpenNeighborhood(store.state.homes,block);
 const hasRoute=()=>validBlock(0);
 const town={zone:'town',housingBlock:null,residential:undefined};
 const vehicleZone=p=>p.zone==='town'||(p.zone==='neighborhood'&&(validBlock(p.housingBlock)||hasRoute()&&publicBlock(p.housingBlock)&&(p.fourStreets||p.residential!=null)));
 // The final ring must also be available during dismount and parking restore.
 const ground=(area,x,z,extended=area.housingBlock===0?validBlock(1):area.housingBlock<roadCount(store.state.homes)-1)=>{
  if(area.zone!=='neighborhood')return validVehicleGround(x,z)||(hasRoute()&&x>=-79.4&&x<=-72&&Math.abs(z+12)<=3.6);
  if(area.residential===true)return loopGround(x,z,validBlock(area.housingBlock))||connector(area,x,z);
  // An open extension replaces the entire old ring, including its island.
  if(area.residential===false&&extended&&x< -25)
   return x>=-53.2&&Math.abs(z)<=3.6;
  return area.residential===false?throughGround(x,z,true)||connector(area,x,z):neighborhoodVehicleGround(x,z);
 };
 const clear=(c,x,z,yaw)=>{
  if(c.zone!=='neighborhood')return clearOfHomes(c,x,z,yaw);
  if(c.residential===false)return true;
  const hx=.98*Math.abs(Math.cos(yaw))+1.84*Math.abs(Math.sin(yaw));
  const hz=1.84*Math.abs(Math.cos(yaw))+.98*Math.abs(Math.sin(yaw));
  // Keep the hull away from facades (including their largest upgrade).
  return Math.abs(z)+hz<12.4||[-27,-9,9,27].every(col=>Math.abs(x-col)>=5.5+hx);
 };
 const cars=new Map();
 BAY.forEach(([x,z],i)=>cars.set('s'+i,{id:'s'+i,kind:'scooter',tier:0,...town,x,z,yaw:Math.PI,speed:0,driver:null,passenger:null,input:null}));
 const carFor=p=>cars.get('a'+p.profile?.id);
 const separation=(a,b)=>a.zone==='neighborhood'&&(a.residential!=null||b.residential!=null)
  ?Math.hypot(streetX(a.x)-streetX(b.x),streetZ(a,a.x,a.z)-streetZ(b,b.x,b.z)):distance(a,b);
 const open=(x,z,except,gap,area=town)=>![...cars.values()].some(c=>c!==except&&sameArea(c,area)&&separation(c,{...area,x,z})<gap);
 const parking=except=>{
  for(const z of [12,-12,36,-36])for(const x of [24,16,32,8,40,48,56,-8,-16,-24,-32,-40,-48,-56]){
   if(open(x,z,except,4.6))return {x,z,yaw:-Math.PI/2};
  }
  return null;
 };
 const ownedDriveway=p=>{
  const h=store.state.homes.find(plot=>plot.owner===p.profile.id);
  if(!h||!Number.isInteger(h.id))return null;
  if(h.address?.zone==='neighborhood'&&validBlock(h.address.block)){
   const pad=neighborhoodDriveway(h.address.lot,h.address.block);
   if(pad&&connected({...p,...pad}))pad.residential=true;
   return pad;
  }
  return PLOT_ROWS[h.id]?{...PLOT_ROWS[h.id],...town}:null;
 };
 function sync(p){
  const owned=p.profile?.ownedCar;
  if(!owned)return;
  const old=carFor(p);
  if(old){old.tier=owned.tier;return;}
  const own=ownedDriveway(p);
  const saved=p.profile[SLOT];
  const modern=Number.isFinite(saved?.yaw)&&samePose(saved?.legacy,owned)
   ?{...pose(saved.x,saved.z,wrap(saved.yaw)),...(saved.zone==='neighborhood'?{zone:'neighborhood',housingBlock:saved.housingBlock,residential:saved.residential}:town)}:null;
  // Previously saved driveway centres still belong to the same lots.
  if(modern?.zone==='neighborhood'&&catalogBlock(modern.housingBlock)&&modern.residential==null&&Math.abs(modern.z)>8)modern.residential=true;
  // A saved stop on a retired ring still belongs to this block. Use
  // the nearest shoulder, leaving the original save alone until parking.
  if(modern?.zone==='neighborhood'&&modern.residential===false&&
     modern.housingBlock<roadCount(store.state.homes)-1&&modern.x< -38&&
     throughGround(modern.x,modern.z,true)&&!ground(modern,modern.x,modern.z)){
   modern.x=Math.max(-51,modern.x);
   modern.z=clamp(modern.z,-2.5,2.5);
  }
  const original={...pose(owned.x,owned.z,wrap(owned.yaw+Math.PI)),...town};
  const wasPad=PLOT_ROWS.some(d=>formerPad(original.x,original.z,d));
  const last=modern??original;
  // Move a saved car off a retired east lane only if it was on its owner's
  // own pad. Open-street parking and other neighborhoods stay untouched.
  const onRetiredEast=last.zone==='town'&&PLOT_ROWS.some(d=>formerEastPad(last,d));
  const candidate=onRetiredEast
   ?(own?.zone==='town'&&formerEastPad(last,own)?{...pose(own.x,own.z,own.yaw),...town}:null)
   :modern??(formerPad(original.x,original.z,own)?{...pose(own.x,own.z,own.yaw),...town}:wasPad?null:original);
  const loc=candidate&&vehicleZone(candidate)&&ground(candidate,candidate.x,candidate.z)&&clear({...candidate,kind:'car'},candidate.x,candidate.z,candidate.yaw)&&open(candidate.x,candidate.z,null,4.4,candidate)?candidate:parking(null);
  if(loc)cars.set('a'+p.profile.id,{id:'a'+p.profile.id,kind:'car',owner:p.profile.id,tier:owned.tier,...town,...loc,speed:0,driver:null,passenger:null,input:null});
 }
 function persist(c){
  if(c.kind!=='car')return true;
  const owner=Object.values(store.state.profiles).find(p=>p.id===c.owner);
  if(!owner?.ownedCar)return false;
  const old={...owner.ownedCar},previous=owner[SLOT];
  const modern={...pose(c.x,c.z,wrap(c.yaw)),...(c.zone==='neighborhood'?{zone:c.zone,housingBlock:c.housingBlock,...(c.residential!=null?{residential:c.residential}:{})}:{})};
  let legacy=c.zone==='neighborhood'?pose(old.x,old.z,old.yaw):pose(c.x,c.z,wrap(c.yaw+Math.PI));
  if(!legacyValid(legacy)){
   // The old save reader may sanitize a new side lane back to its road.
   // Keep a legal compatibility pose without losing the exact current position.
   const d=PLOT_ROWS[drivewayPlot(c.x,c.z)];
   const road=d?pose(d.x,d.row+layout.roadZ,legacy.yaw):null;
   legacy=road&&legacyValid(road)?road:legacyValid(old)?pose(old.x,old.z,old.yaw):pose(16,12,Math.PI/2);
  }
  Object.assign(owner.ownedCar,legacy);
  owner[SLOT]={...modern,legacy};
  try{store.save();return true;}catch{
   try{
    const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles?.[owner.username];
    if(saved&&samePose(saved.ownedCar,owner.ownedCar)&&saved.ownedCar.tier===owner.ownedCar.tier&&samePose(saved[SLOT],modern)&&saved[SLOT].zone===modern.zone&&saved[SLOT].housingBlock===modern.housingBlock&&samePose(saved[SLOT].legacy,legacy))return true;
   }catch{}
   owner.ownedCar=old;
   if(previous===undefined)delete owner[SLOT];else owner[SLOT]=previous;
   return false;
  }
 }
 const fresh=(p,now)=>vehicleZone(p)&&p.grounded&&Math.abs(p.y)<1&&now-p.updated<=2500;
 const get=p=>p.vehicleSeat?cars.get(p.vehicleSeat.car):null;
 function stepX(c,dx,lane){
  return lane&&c.zone==='neighborhood'?addressX(streetX(c.x)+dx):c.x+dx;
 }
 function position(c,seat,lane){
  const side=c.kind==='car'?(seat==='driver'?-.50:.50):0;
  const y=c.kind==='car'?0.48:0.22;
  const x=stepX(c,Math.cos(c.yaw)*side,lane),dz=-Math.sin(c.yaw)*side;
  const z=lane?addressZ(c,x,streetZ(c,c.x,c.z)+dz):c.z+dz;
  return {x,z,y,yaw:c.yaw,moving:Math.abs(c.speed)>OVER};
 }
 function broadcastPose(p,c){
  const lane=connected(p);
  Object.assign(p,position(c,p.vehicleSeat.seat,lane),{grounded:false,residential:lane?c.residential:undefined});
 }
 function safeExit(p,c,side){
  const radius=c.kind==='scooter'?1.15:2.3;
  const cos=Math.cos(c.yaw),sin=Math.sin(c.yaw);
  for(const [a,b] of [[radius*side,0],[-radius*side,0],[radius*side,1.5],[-radius*side,1.5],[0,-2.3],[0,2.3]]){
   const x=stepX(c,cos*a+sin*b,connected(p)),dz=-sin*a+cos*b;
   const z=connected(p)?addressZ(c,x,streetZ(c,c.x,c.z)+dz):c.z+dz;
   // When the road extends under a stopped car, allow walking off the old ring.
   const formerRing=c.zone==='neighborhood'&&c.residential===false&&c.housingBlock<roadCount(store.state.homes)-1&&
    Math.hypot(c.x+46,c.z)<=7.8&&x>=-53.2&&Math.abs(z)<10;
   if((ground(c,x,z)||formerRing)&&open(x,z,c,2.1,c)&&!online().some(q=>q!==p&&sameArea(q,c)&&!q.vehicleSeat&&separation(q,{...c,x,z})<.8))return {x,z};
  }
  return null;
 }
 function release(p,forced=false,{requireSavedParking=false}={}){
  const c=get(p);
  if(!c){p.vehicleSeat=null;return {text:'Already on foot.'};}
  if(!forced&&Math.abs(c.speed)>OVER)return {error:'Let the vehicle stop before getting out.'};
  const seat=p.vehicleSeat.seat;
  const landing=safeExit(p,c,seat==='driver'?-1:1);
  if(!forced&&!landing)return {error:'Stop somewhere with room to get out.'};
  // The explicit park action must persist before changing seats or the player pose.
  if(requireSavedParking&&!persist(c))return {error:'Could not save the parking position. You are still in the car; try again.'};
  if(seat==='driver'){c.input=null;c.speed=0;}
  c[seat]=null;
  p.vehicleSeat=null;
  Object.assign(p,landing??{x:c.x,z:c.z},{y:0,grounded:true,moving:false});
  const saved=requireSavedParking||persist(c);
  return {text:saved?'Back on foot.':'Back on foot. Parking position could not be saved.',exit:{x:p.x,z:p.z}};
 }
 function travel(p,c,own,requested){
  if(!hasRoute()||!c||c!==own||c.kind!=='car'||p.vehicleSeat?.seat!=='driver'||!sameArea(p,c)||Math.abs(c.speed)>OVER)
   return {error:'Stop your car by the neighborhood sign to travel.'};
  const toNeighborhood=c.zone==='town';
  if(c.residential|| (toNeighborhood?(c.x> -74.5||Math.abs(c.z+12)>2.7):(c.zone!=='neighborhood'||c.x<37.6||Math.abs(c.z)>2.7)))
   return {error:'Stop your car by the neighborhood sign to travel.'};
  const home=store.state.homes.find(h=>h.owner===p.profile.id);
  if(requested!==undefined&&(!toNeighborhood||!validBlock(requested)))return {error:'Choose an open neighborhood.'};
  const block=requested??(validBlock(home?.address?.block)?home.address.block:0);
  const area=toNeighborhood?{zone:'neighborhood',housingBlock:block,residential:undefined}:town;
  const riders=online().filter(q=>q.vehicleSeat?.car===c.id&&sameArea(q,c));
  if(!riders.includes(p)||riders.length!==(c.passenger===null?1:2))return {error:'Wait for everyone in the car to reconnect.'};
  const bays=toNeighborhood?[[37,0],[32,0],[27,0]]:[[-72,-12],[-66,-12],[-61,-12]];
  const slot=bays.find(([x,z])=>open(x,z,c,4.4,area)&&!online().some(q=>sameArea(q,area)&&!q.vehicleSeat&&separation(q,{...c,x,z})<2.2));
  if(!slot)return {error:'The road is blocked on the other side. Try again in a moment.'};
  const before={...c};
  Object.assign(c,area,{x:slot[0],z:slot[1],yaw:toNeighborhood?Math.PI/2:-Math.PI/2,speed:0,input:null});
  if(!persist(c)){Object.assign(c,before);return {error:'Could not save the car transfer. Nobody was moved.'};}
  for(const rider of riders){
   Object.assign(rider,area,{interiorBusiness:null,skate:null,rest:'',updated:0});
   broadcastPose(rider,c);
  }
  return {text:'Arrived.',travel:{...area,x:c.x,z:c.z,yaw:c.yaw},riders};
 }
 function call(p,m,now){
  const own=carFor(p), c=get(p);
  if(m.operation==='travel')return travel(p,c,own,m.housingBlock);
  if(m.operation==='exit')return release(p);
  if(m.operation==='enter'){
   const target=cars.get(m.car), seat=m.seat;
   if(c||playing(p)||!fresh(p,now)||!target||!sameArea(p,target)||!['driver','passenger'].includes(seat)||separation(p,target)>3.2||
      Math.abs(target.speed)>OVER||target[seat]!==null||
      (seat==='passenger'?target.kind!=='car':target.owner!=null&&target.owner!==p.profile.id))
    return {error:'Choose an empty seat on a stopped vehicle nearby.'};
   if(connected(p)&&target.zone==='neighborhood'&&target.residential==null)
    target.residential=Math.abs(target.z)>8;
   target[seat]=p.profile.id;p.vehicleSeat={car:target.id,seat};broadcastPose(p,target);
   return {text:seat==='driver'?'Drive with WASD or the thumbstick. Release to stop.':'Riding along. Wait until stopped to get out.'};
  }
  if(m.operation==='recall'){
   const lot=m.destination==='lot'&&p.zone==='town'&&distance(p,carLot)<=carLot.radius?parking(own):null;
   const dest=lot?{...lot,...town}:m.destination==='home'?ownedDriveway(p):null;
   if(!own||!fresh(p,now)||c||!dest||!sameArea(p,dest)||m.destination==='home'&&separation(p,dest)>5||own.driver!=null||own.passenger!=null||!open(dest.x,dest.z,own,4.4,dest))
    return {error:'Walk to the lot or your own driveway. All car seats must be empty.'};
   const old={x:own.x,z:own.z,yaw:own.yaw,zone:own.zone,housingBlock:own.housingBlock,residential:own.residential};
   Object.assign(own,town,dest);
   if(!persist(own)){Object.assign(own,old);return {error:'Could not save the recalled position.'};}
   return {text:'Your car is parked nearby.'};
  }
  if(m.operation==='park'&&c===own&&p.vehicleSeat?.seat==='driver'){
   const home=ownedDriveway(p);
   if(!home||!sameArea(c,home)||separation(c,home)>5||Math.abs(c.speed)>OVER||c.passenger!==null||!open(home.x,home.z,c,4.4,home))return {error:'Stop near your empty home driveway and let the passenger out first.'};
   const old={x:c.x,z:c.z,yaw:c.yaw};
   Object.assign(c,pose(home.x,home.z,home.yaw));
   const answer=release(p,false,{requireSavedParking:true});
   if(answer.error)Object.assign(c,old);
   return answer.error?answer:{...answer,text:'Parked at your home.'};
  }
  if(m.operation==='return'&&c?.kind==='scooter'&&p.vehicleSeat?.seat==='driver'){
   if(!atBay(c.x,c.z)||Math.abs(c.speed)>OVER)return {error:'Stop in the scooter bay first.'};
   const bay=BAY.map(([x,z])=>({x,z})).find(q=>open(q.x,q.z,c,1.4));
   if(!bay)return {error:'The scooter rack is full.'};
   const old={x:c.x,z:c.z,yaw:c.yaw};
   Object.assign(c,bay,{yaw:Math.PI});
   const answer=release(p);
   if(answer.error)Object.assign(c,old);
   return answer.error?answer:{...answer,text:'Scooter returned.'};
  }
  return {error:'That vehicle action is unavailable.'};
 }
 function input(p,m,now){
  const c=get(p);
  if(c&&p.vehicleSeat.seat==='driver'&&c.driver===p.profile?.id&&sameArea(c,p)&&vehicleZone(p)&&
    [m.throttle,m.steer].every(n=>Number.isFinite(n)&&Math.abs(n)<=1))c.input={throttle:m.throttle,steer:m.steer,at:now};
 }
 function tick(now,dt){
  for(const c of cars.values()){
   const impulse=c.driver!==null&&c.input&&now-c.input.at<=TIMEOUT?c.input:null;
   if(!impulse){c.speed=0;c.input=null;continue;}
   // Only cross when every occupied seat understands the continuous route.
   const riders=online().filter(p=>p.vehicleSeat?.car===c.id);
   const through=hasRoute()&&c.kind==='car'&&riders.length===(c.passenger===null?1:2)&&riders.every(connected);
   // A passenger must have the same solid road as the driver.
   const four=through&&riders.every(p=>p.fourStreets);
   const growing=four&&riders.every(p=>p.growingLane);
   const last=growing?roadCount(store.state.homes)-1:four?streetCount-1:Number(through&&validBlock(1));
   const ready=four?Math.min(last,...riders.map(readyIndex)):Number(last&&riders.every(p=>p.mapleLane&&p.mapleReady));
   const first=growing?Math.max(...riders.map(readyFrom)):0;
   const steps=Math.max(1,Math.ceil(dt/.025)),step=dt/steps,limit=c.kind==='scooter'?7:10;
   for(let i=0;i<steps;i++){
    c.speed=clamp(c.speed+impulse.throttle*7*step,c.kind==='scooter'?-3.5:-4,limit);
    if(!impulse.throttle)c.speed=coast(c.speed,5*step);
    const k=clamp((Math.abs(c.speed)-2)/(limit-2),0,1),curve=k*k*(3-2*k);
    const steer=1.8+((c.kind==='scooter'?1.05:.85)-1.8)*curve;
    const turned=wrap(c.yaw-impulse.steer*steer*step*(c.speed<-.01?-1:1));
    if(clear(c,c.x,c.z,turned))c.yaw=turned;
    const x=stepX(c,-Math.sin(c.yaw)*c.speed*step,through),dz=-Math.cos(c.yaw)*c.speed*step;
    // Integrate in metres in the driver's view, then apply the existing
    // road, driveway and parking rules at the original block address.
    const worldZ=streetZ(c,c.x,c.z)+dz;
    const residential=through&&c.zone==='neighborhood'&&worldZ*Math.sign(loopCenter(c.housingBlock))>=26;
    const frame=through&&c.zone==='neighborhood'?{...c,residential}:c;
    const z=through?addressZ(frame,x,worldZ):c.z+dz;
    const gap=.58*(c.kind==='car'?3.7:1.2);
    const next=through?otherSide(frame,x,z,ready,first):null;
    if(next)next.residential=next.zone==='neighborhood'?false:undefined;
    if(!next&&through&&!residential&&c.zone==='neighborhood'&&
       ((c.housingBlock<last&&x< -53.2&&x<c.x)||(c.housingBlock>0&&x>64.8&&x>c.x))){
     c.speed=0;break;
    }
    const area=next??frame,nx=next?.x??x,nz=next?.z??z;
    // A car can be on the outside of the old ring when the next block
    // opens. Let it steer back onto the new road without teleporting.
    const rejoin=c.zone==='neighborhood'&&c.housingBlock<ready&&c.residential===false&&
     c.x< -25&&nx< -25&&(nx>=-53.2||nx>=c.x)&&Math.abs(c.z)>3.6&&Math.abs(nz)<=Math.abs(c.z);
    if((!rejoin&&!ground(area,nx,nz,area.housingBlock<ready))||!clear(area,nx,nz,c.yaw)||!open(nx,nz,c,gap,area)){
     c.speed=0;break;
    }
    if(next){
     Object.assign(c,next);
     for(const p of riders)Object.assign(p,{zone:c.zone,housingBlock:c.housingBlock,updated:now});
    }else{c.x=x;c.z=z;c.residential=frame.residential;}
   }
  }
  for(const p of online()){const c=get(p);if(c)broadcastPose(p,c);}
 }
 function view(viewer,areas=new Map()){
  const own=carFor(viewer);
  const ableRecall=own&&own.driver===null&&own.passenger===null;
  const address=ownedDriveway(viewer);
  const home=address&&sameArea(viewer,address)?address:null;
  const parkHome=!!home&&!!own&&sameArea(own,home)&&own?.driver===viewer.profile.id&&own.passenger===null&&Math.abs(own.speed)<=OVER&&separation(own,home)<=5;
  const lane=connected(viewer);
  const key=lane?viewer:viewer.zone==='neighborhood'?viewer.housingBlock:viewer.zone;
  if(!areas.has(key)){
   areas.set(key,[...cars.values()].filter(c=>sameArea(c,viewer)||acrossLane(viewer,c)).map(c=>({
    owner:c.owner,row:{id:c.id,kind:c.kind,tier:c.tier,...(lane?worldPoint(c,{x:c.x,z:c.z}):{x:c.x,z:c.z}),yaw:c.yaw,speed:c.speed,
     driver:c.driver,passenger:c.passenger,canDrive:c.kind==='scooter'}
   })));
  }
  // Ownership is private. Only the owner's capability differs.
  return {rows:areas.get(key).map(({owner,row})=>owner===viewer.profile.id&&!row.canDrive?{...row,canDrive:true}:row),
   self:viewer.vehicleSeat??null,recallHome:!!ableRecall&&!!home&&separation(viewer,home)<=5,parkHome};
 }
 return {sync,call,input,tick,view,release,get,canPurchase:p=>!get(p)&&!playing(p)&&(!carFor(p)||carFor(p).driver===null&&carFor(p).passenger===null), parkingAvailable:()=>!!parking(null)};
}

