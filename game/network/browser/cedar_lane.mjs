// Only the public presentation crosses the junction. Stored plots, movement,
// doorstep checks and parking always use the original zone-local frames.
export const westEdge=-79.2;
export const inGrove=p=>p.zone==='neighborhood'&&p.housingBlock===0;
const inMaple=p=>p.zone==='neighborhood'&&p.housingBlock===1;
export const connected=p=>p.cedarLane===true&&(p.zone==='town'||inGrove(p)||(p.mapleLane===true&&inMaple(p)));
// Match the connected street survey in cedar_grove.gd and its Blender bake.
// Both loops use the original lot coordinates. Stretch only the empty
// middle of the block, leaving doors, mailboxes and parking at 1:1 scale.
export const loopCenter=block=>block===1?58:-58;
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
 if(!inGrove(area)&&!inMaple(area))return z;
 if(area.residential)return loopCenter(area.housingBlock)+loopDepth(z);
 const side=inMaple(area)?-1:1;
 return z+side*sweep(x)*(1-.16*Math.max(0,Math.min(5,-side*z-6)));
}
export function addressZ(area,x,z){
 if(!inGrove(area)&&!inMaple(area))return z;
 if(area.residential)return loopAddress(z-loopCenter(area.housingBlock));
 const side=inMaple(area)?-1:1,arc=sweep(x),at=side*z;
 if(at>=arc-6)return z-side*arc;
 if(at<=.2*arc-11)return z-side*.2*arc;
 return side*((at-arc+6)/(1+.16*arc)-6);
}
export const worldPoint=(area,row)=>inGrove(area)||inMaple(area)
 ?{...row,x:streetX(row.x)-(inMaple(area)?278:144),z:streetZ(area,row.x,row.z)-12}:row;
export function otherSide(area,x,z,maple=false){
 if(area.residential)return null;
 if(maple&&Math.abs(z)<=3.6){
  if(inGrove(area)&&x< -53.2)return {zone:'neighborhood',housingBlock:1,x:x+118,z};
  if(inMaple(area)&&x>64.8)return {zone:'neighborhood',housingBlock:0,x:x-118,z};
 }
 if(inGrove(area)&&x>westEdge+144)return {zone:'town',housingBlock:null,x:x-144,z:z-12};
 if(area.zone==='town'&&x<westEdge)return {zone:'neighborhood',housingBlock:0,x:x+144,z:z+12};
 return null;
}
export function acrossLane(q,p){
 if(!connected(q))return false;
 if(inMaple(q)||inMaple(p)){
  if(!q.mapleLane||!((inMaple(q)&&inGrove(p))||(inMaple(p)&&inGrove(q))))return false;
 }else if(q.zone===p.zone||!(inGrove(p)||p.zone==='town'))return false;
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
