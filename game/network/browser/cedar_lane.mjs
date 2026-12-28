// Only the public presentation crosses the junction. Stored plots, movement,
// doorstep checks and parking always use the original zone-local frames.
export const westEdge=-79.2;
export const inGrove=p=>p.zone==='neighborhood'&&p.housingBlock===0;
export const connected=p=>p.cedarLane===true&&(p.zone==='town'||inGrove(p));
export const worldPoint=(area,row)=>inGrove(area)?{...row,x:row.x-120,z:row.z-12}:row;
export function otherSide(area,x,z){
 if(inGrove(area)&&x>westEdge+120)return {zone:'town',housingBlock:null,x:x-120,z:z-12};
 if(area.zone==='town'&&x<westEdge)return {zone:'neighborhood',housingBlock:0,x:x+120,z:z+12};
 return null;
}
export function acrossLane(q,p){
 if(!connected(q)||q.zone===p.zone||!(inGrove(p)||p.zone==='town'))return false;
 const a=worldPoint(q,q),b=worldPoint(p,p);
 return Math.abs(a.z+12)<24&&Math.abs(b.z+12)<24&&Math.hypot(a.x-b.x,a.z-b.z)<40;
}
export function cedarLots(homes){
 return Array.from({length:8},(_,lot)=>{
  const h=homes[6+lot];
  return {lot,occupied:h?.owner!=null,variant:h?.variant??'starter',paint:h?.paint??'default',
   trees:h?.yardUpgrades?.trees===true,fence:h?.yardUpgrades?.fence===true,decor:h?.yardUpgrades?.decor===true};
 });
}
