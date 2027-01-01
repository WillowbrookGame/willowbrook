import {survey} from '../mainland_m2/survey.mjs';
import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import assert from 'node:assert/strict';
const dir=process.argv[2],{at}=survey(dir);
const circuit=JSON.parse(readFileSync(join(dir,'circuit.json')));
const probes=circuit.map(([x,z])=>{
  const p=at(x,z);
  assert(p?.shelf && p.depth>2.5 && p.depth<5,'unusable arc '+[x,z,JSON.stringify(p)]);
  return [x,z,p.y];
});
writeFileSync(join(dir,'probes.json'),JSON.stringify(probes));
const depths=probes.map(([,,y])=>-.16-y);
console.log({samples:depths.length, min:Math.min(...depths),max:Math.max(...depths)});
// Match the empty berth ray in game/test_ferry_clearance.gd. Check the
// hull edges as well, so a coarse shelf triangle cannot slope through
// the stern while the centre of the channel still looks deep enough.
for(const [x,z] of [[-.4,60.9],[-1.86,59.81],[1.16,59.81],[-1.86,60],[1.16,60]]){
  const bed=at(x,z);
  assert(bed?.shelf && bed.y<-.65,'Shelf too high in Town ferry berth at '+[x,z]);
}
console.log('Town ferry berth clear on host');
// Check both directions as a swimmer and diver on the same host adapter.
const {mainland}=await import('../mainland_m3a/land.mjs');
const land=mainland(dir);
for(const coastDepth of [0,1.35]){
  const path=coastDepth?probes.slice().reverse():probes;
  let previous;
  for(const [x,z] of [...path,path[0]]){
    const pose={zone:'town',mainland:true,grounded:false,x,z,y:-.62-coastDepth,coastDepth};
    assert(land.accepts(pose));
    if(previous)assert(land.transition(previous,pose,250));
    previous={...pose,updated:0,profile:{diveIntroduction:true,platformGear:true}};
  }
  console.log('Accepted whole circuit on host at depth',coastDepth);
}
