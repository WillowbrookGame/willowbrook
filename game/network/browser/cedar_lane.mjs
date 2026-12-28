import {blockLimit} from './standalone-runtime/public/neighborhood-housing.js';
import {openNeighborhoodCount} from './housing_addresses.mjs';

// Only the public presentation crosses the junction. Stored plots, movement,
// doorstep checks and parking always use the original zone-local frames.
export const westEdge=-79.2;
export const inGrove=p=>p.zone==='neighborhood'&&p.housingBlock===0;
export const streetCount=4;
export const publicBlock=id=>Number.isInteger(id)&&id>=0&&id<streetCount;
export const catalogBlock=id=>Number.isInteger(id)&&id>=0&&id<blockLimit;
export const roadCount=homes=>Math.min(blockLimit,Math.max(streetCount,openNeighborhoodCount(homes)));
const onStreet=p=>p.zone==='neighborhood'&&catalogBlock(p.housingBlock);
export const connected=p=>p.cedarLane===true&&(p.zone==='town'||inGrove(p)||
 (onStreet(p)&&p.mapleLane===true&&(p.housingBlock===1||p.fourStreets===true&&(publicBlock(p.housingBlock)||p.growingLane===true))));
export const readyIndex=m=>catalogBlock(m.readyStreet)?m.readyStreet:0;
export const readyFrom=m=>catalogBlock(m.firstStreet)?m.firstStreet:0;
// Send only the extra exteriors within one crossing of this viewer.
// The total route length still comes from the committed address count.
export function nearbyStreets(homes,viewer){
 const block=viewer.zone==='neighborhood'?viewer.housingBlock:0;
 const start=Math.max(streetCount,block-1);
 const end=Math.min(roadCount(homes),block+2);
 return Array.from({length:Math.max(0,end-start)},(_,i)=>cedarLots(homes,start+i));
}
// Match the connected street survey in cedar_grove.gd and its Blender bake.
// Both loops use the original lot coordinates. Stretch only the empty
// middle of the block, leaving doors, mailboxes and parking at 1:1 scale.
export const loopCenter=block=>block%2?58:-58;
export const loopDepth=z=>z+2*Math.max(-6,Math.min(6,z));
export const loopAddress=d=>d-Math.max(-12,Math.min(12,d*2/3));
// The 16 m gap between lots holds the connector. Keep the original
// coordinates for standalone streets and all stored home addresses.
export const streetX=x=>x-8+8*Math.max(-1,Math.min(1,x/1.5));
export const addressX=x=>x+8-8*Math.max(-1,Math.min(1,(x+8)/9.5));
function sweep(x){
 const t=Math.max(0,Math.min(1,(27-Math.abs(x))/21));
 return 8.5*t*t*(3-2*t);
}
export function streetZ(area,x,z){
 if(!onStreet(area))return z;
 if(area.residential)return loopCenter(area.housingBlock)+loopDepth(z);
 const side=area.housingBlock%2?-1:1;
 return z+side*sweep(x)*(1-.16*Math.max(0,Math.min(5,-side*z-6)));
}
export function addressZ(area,x,z){
 if(!onStreet(area))return z;
 if(area.residential)return loopAddress(z-loopCenter(area.housingBlock));
 const side=area.housingBlock%2?-1:1,arc=sweep(x),at=side*z;
 if(at>=arc-6)return z-side*arc;
 if(at<=.2*arc-11)return z-side*.2*arc;
 return side*((at-arc+6)/(1+.16*arc)-6);
}
export const worldPoint=(area,row)=>onStreet(area)
 ?{...row,x:streetX(row.x)-(144+134*area.housingBlock),z:streetZ(area,row.x,row.z)-12}:row;
export function otherSide(area,x,z,lastReady=0,firstReady=0){
 if(area.residential)return null;
 if(onStreet(area)&&Math.abs(z)<=3.6){
  const i=area.housingBlock;
  if(i<lastReady&&x< -53.2)return {zone:'neighborhood',housingBlock:i+1,x:x+118,z};
  if(i>firstReady&&i<=lastReady&&x>64.8)return {zone:'neighborhood',housingBlock:i-1,x:x-118,z};
 }
 if(inGrove(area)&&x>westEdge+144)return {zone:'town',housingBlock:null,x:x-144,z:z-12};
 if(area.zone==='town'&&x<westEdge)return {zone:'neighborhood',housingBlock:0,x:x+144,z:z+12};
 return null;
}
export function acrossLane(q,p){
 if(!connected(q))return false;
 const index=p=>p.zone==='town'?-1:onStreet(p)?p.housingBlock:null;
 const i=index(q),j=index(p);
 if(j===null||Math.abs(i-j)!==1)return false;
 if(Math.max(i,j)>0&&!q.mapleLane)return false;
 if(Math.max(i,j)>1&&!q.fourStreets)return false;
 if(Math.max(i,j)>=streetCount&&!q.growingLane)return false;
 const a=worldPoint(q,q),b=worldPoint(p,p);
 return Math.abs(a.z+12)<24&&Math.abs(b.z+12)<24&&Math.hypot(a.x-b.x,a.z-b.z)<40;
}
export function cedarLots(homes,block=0){
 return Array.from({length:8},(_,lot)=>{
  const h=homes[6+block*8+lot];
  return {lot,occupied:h?.owner!=null,variant:h?.variant??'starter',paint:h?.paint??'default',
   trees:h?.yardUpgrades?.trees===true,fence:h?.yardUpgrades?.fence===true,decor:h?.yardUpgrades?.decor===true};
 });
}
