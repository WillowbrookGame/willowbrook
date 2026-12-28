// Only the public presentation crosses the junction. Stored plots, movement,
// doorstep checks and parking always use the original zone-local frames.
export const westEdge=-79.2;
export const inGrove=p=>p.zone==='neighborhood'&&p.housingBlock===0;
const inMaple=p=>p.zone==='neighborhood'&&p.housingBlock===1;
export const connected=p=>p.cedarLane===true&&(p.zone==='town'||inGrove(p)||(p.mapleLane===true&&inMaple(p)));
// Match the connected street survey in cedar_grove.gd and its Blender bake.
// Only the verge opposite the houses on the outer arc expands. Saved street
// coordinates stay rectangular, including every driveway and both junctions.
function sweep(x){
 const t=Math.max(0,1-Math.abs(x-4.8)/31.8);
 return 11.4*t*t*(3-2*t);
}
export function streetZ(area,x,z){
 if(!inGrove(area)&&!inMaple(area))return z;
 const side=inMaple(area)?-1:1;
 return z+side*sweep(x)*(1-.16*Math.max(0,Math.min(5,-side*z-6)));
}
export function addressZ(area,x,z){
 if(!inGrove(area)&&!inMaple(area))return z;
 const side=inMaple(area)?-1:1,arc=sweep(x),at=side*z;
 if(at>=arc-6)return z-side*arc;
 if(at<=.2*arc-11)return z-side*.2*arc;
 return side*((at-arc+6)/(1+.16*arc)-6);
}
export const worldPoint=(area,row)=>inGrove(area)||inMaple(area)
 ?{...row,x:row.x-(inMaple(area)?202:120),z:streetZ(area,row.x,row.z)-12}:row;
export function otherSide(area,x,z,maple=false){
 if(maple&&Math.abs(z)<=3.6){
  if(inGrove(area)&&x< -41.2)return {zone:'neighborhood',housingBlock:1,x:x+82,z};
  if(inMaple(area)&&x>40.8)return {zone:'neighborhood',housingBlock:0,x:x-82,z};
 }
 if(inGrove(area)&&x>westEdge+120)return {zone:'town',housingBlock:null,x:x-120,z:z-12};
 if(area.zone==='town'&&x<westEdge)return {zone:'neighborhood',housingBlock:0,x:x+120,z:z+12};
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
