// Desktop survey only. The game does not import this module.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {worldPoint, streetZ, addressZ, addressX, streetX, roadCount, streetCount} from '../../game/network/browser/cedar_lane.mjs';
import {blockLimit, blockSize, neighborhoodDoor} from '../../game/network/browser/standalone-runtime/public/neighborhood-housing.js';
import {townHomeAddresses} from '../../game/network/browser/housing_addresses.mjs';
import {loadSea, polygon} from '../island_i1/helm_world.mjs';
import {OceanChart} from '../island_i1/ocean_chart.mjs';
import {Crossing} from '../island_i1/voyage_cross.mjs';
import {field} from '../island_i1/voyage_bay.mjs';

const read = name => readFileSync(new URL(name,import.meta.url),'utf8');
const island = fileURLToPath(new URL('../island_i1/',import.meta.url));
const source = JSON.parse(read('layout.json'));
const {road,park,skyhill}=source;
const sea = new Crossing(loadSea(island,true,true,true)).pier.sea;
const ocean = new OceanChart(island,sea);
const hull = JSON.parse(read('../island_i1/survey.json'));
const names = [...read('../../game/home/neighborhood/neighborhood_names.gd').split(']')[0].matchAll(/"([^"]+)"/g)].map(m=>m[1]);
assert.deepEqual([streetCount,blockLimit,names.length],[road.start,road.total,road.total]);
assert.deepEqual([field.x,field.z],source.runway);
assert.deepEqual(ocean.snow,source.snow);
assert.deepEqual(ocean.reef,source.reef);
const mix=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*t);
const close=p=>[...p,p[0]];
const origin=([x,z])=>({x,z});
const length=([x,z],[u,v])=>Math.hypot(x-u,z-v);
const rect=([l,t,r,b])=>[[l,t],[r,t],[r,b],[l,b]];

const offset=([x,z])=>[park.origin[0]+x,park.origin[1]+z];
assert.equal(park.origin[2],0);
const between=(a,b,n)=>Array.from({length:n},(_,j)=>mix(a,b,j/n));
function samples(points,step=1) {
  const out=[];
  for(let i=1;i<points.length;i++){
    const a=points[i-1], b=points[i];
    out.push(...between(a,b,Math.ceil(length(a,b)/step)));
  }
  return [...out,points.at(-1)];
}
function curve(p,n,loop=true){
  for(let pass=0;pass<n;pass++){
    const out=loop?[]:[p[0]];
    for(let i=0;i<p.length-(loop?0:1);i++){
      const a=p[i],b=p[(i+1)%p.length];
      out.push(mix(a,b,.23),mix(a,b,.77));
    }
    if(!loop)out.push(p.at(-1));
    p=out;
  }
  return p;
}
// Keep the ferry cut square. Rounding across the bow here would fill the berth.
const rim=curve(source.coast.slice(0,-1),2);
const start=rim.findIndex(([x,z])=>x>-2.16 && z===59.8);
assert(start>=0 && rim[start-1][1]===59.8);
rim.splice(start,0,[-2.16,59.8],[-2.16,58.88],[2.29,58.88],[2.29,59.8]);
const lakes=source.lakes.map(q=>curve(q,2));
for(const [x,z,w,h] of source.ponds)lakes.push(Array.from({length:52},(_,i)=>{
  const a=i*Math.PI/26,t=1+.087*Math.sin(5*a)+.055*Math.sin(7*a)+.03*Math.sin(13*a);
  return [x+w*Math.cos(a)*t,z+h*Math.sin(a)*t];
}));
const rivers=source.rivers.map(q=>curve(q,3,false));
const coast=polygon(rim);
const ponds=lakes.map(polygon);
const gap=(p)=>coast(origin(p)).gap;
function distance(p,line){
  let best=Infinity;
  for(let j=1;j<line.length;j++){
    const [x,z]=line[j-1],dx=line[j][0]-x,dz=line[j][1]-z;
    const t=Math.min(1,Math.max(0,((p[0]-x)*dx+(p[1]-z)*dz)/(dx*dx+dz*dz||1)));
    best=Math.min(best,Math.hypot(p[0]-x-t*dx,p[1]-z-t*dz));
  }
  return best;
}
function dry(p){
  const q=origin(p);
  return Math.min(gap(p),...ponds.map(b=>-b(q).gap),...rivers.map((r,i)=>distance(p,r)-(i===1||i===2?5:3.5)));
}
function minBy(points,measure){
  let at,metres=Infinity;
  for(const p of points){
    const v=measure(p);
    if(v<metres){metres=v;at=p}
  }
  return {metres,at};
}
const tests={};
function clear(name,line,measure,buffer=0){
  const nearest=minBy(line,measure);
  tests[name]={count:line.length,...nearest,buffer};
  assert(nearest.metres>=buffer,name+' '+JSON.stringify(nearest));
}
function crosses(a,b,c,d){
  const side=([x,y],[u,v],[s,t])=>(u-x)*(t-y)-(v-y)*(s-x);
  return side(a,b,c)*side(a,b,d)<0 && side(c,d,a)*side(c,d,b)<0;
}
for(let i=0;i<rim.length;i++)for(let j=i+2;j<rim.length;j++)
  assert(!crosses(rim[i],rim[(i+1)%rim.length],rim[j],rim[(j+1)%rim.length]),'crossed coastline');
const streets=[],lots=[],streetPoints=[],walks=[];
assert.equal(road.datumY,0);
assert.equal(road.throughHalfWidth,road.spurHalfWidth);
assert.equal(new Set(names).size,blockLimit);
const lane=(block,residential=false)=>({zone:'neighborhood',housingBlock:block,residential});
function point(a,x,z){
  const p=worldPoint(a,{x,z});
  return [p.x,p.z];
}
const [east,z0]=road.origin;
for(let i=0;i<blockLimit;i++){
  const x=east-i*road.step,side=i%2?1:-1,area=lane(i),loop=lane(i,true);
  const junction=point(area,0,0),center=point(loop,0,0),roundabout=point(area,-46,0);
  assert.deepEqual(junction,[x-8,z0-8.5*side]);
  assert.deepEqual(center,[x-8,z0+58*side]);
  assert.deepEqual(roundabout,[x-62,z0]);
  const through=Array.from({length:241},(_,j)=>point(area,-53.2+118*j/240,0));
  if(i)assert(length(through.at(-1),streets[i-1].through[0])<1e-6);
  const ring=[];
  for(const [q,[u,v]] of [[42,3],[-52,3],[-52,-3],[42,-3]].entries())
    for(let j=0;j<=16;j++){
      const a=(q+j/16)*Math.PI/2;
      ring.push([x+u+9*Math.cos(a),center[1]+v+9*Math.sin(a)]);
    }
  const spur=[junction,[center[0],center[1]-side*12]];
  const reserve=[junction,[junction[0],junction[1]-side*30]];
  const street={i,name:names[i],junction,center,roundabout,through,loop:close(ring),spur,reserve};
  streets.push(street);
  streetPoints.push(...samples(through),...samples(spur),...samples(reserve));
  walks.push(...samples(street.loop));
  for(let slot=0;slot<blockSize;slot++){
    const id=townHomeAddresses.length+i*blockSize+slot;
    const door=neighborhoodDoor(id);
    assert(door.block===i&&door.lot===slot);
    const home=point(loop,door.x,-door.side*16);
    assert.equal(home[1],center[1]-door.side*28);
    assert.equal(addressX(streetX(door.x)),door.x);
    assert(Math.abs(addressZ(loop,door.x,streetZ(loop,door.x,door.z))-door.z)<1e-7);
    const driveway=point(loop,door.x+6.9,-door.side*10.6);
    // Reserve an entire 16 × 20 m lot around the origin, including the driveway side.
    const pad=[home[0]-8,home[1]-10,home[0]+8,home[1]+10];
    assert(pad[1]>=road.publicStripZ[0] && pad[3]<=road.publicStripZ[1]);
    for(const {pad:b} of lots)
      assert(pad[2]<=b[0]||pad[0]>=b[2]||pad[3]<=b[1]||pad[1]>=b[3],'Overlapping housing pads');
    lots.push({id,block:i,slot,home,door:point(loop,door.x,door.z),driveway,pad});
  }
}
const growth=[];
assert.equal(roadCount(Array(townHomeAddresses.length)),road.start);
for(let occupied=1;occupied<=blockLimit;occupied++){
  const n=roadCount(Array(townHomeAddresses.length+blockSize*occupied));

  assert.equal(n,Math.max(road.start,occupied));
  const cap=streets[n-1].roundabout;
  assert(dry(cap)>road.endRadius+1.2);
  growth.push({built:occupied,roads:n,greens:n-occupied,wilderness:blockLimit-n,cap});
}
clear('roadAndSpur',streetPoints,dry,road.throughHalfWidth+.5);
clear('loopSidewalks',walks,dry,road.loopOuterRadius-9+.5);
clear('lots',lots.flatMap(l=>samples(close(rect(l.pad)))),dry,1);
const box=rect(park.reserve),site=polygon(box);
assert.equal(park.reserve[2]-park.reserve[0],220);
assert.equal(park.reserve[3]-park.reserve[1],150);
assert.deepEqual(park.access[0],streets[3].junction);
assert.deepEqual(park.access.at(-1),offset(park.gate));
assert.deepEqual(park.apron.at(-1),offset(park.annex));
// End the lake circuit at the same fork where the park feeder ends.
const hike=[...curve(source.hike.slice(0,4),2,false).slice(0,-1),...curve(source.hike.slice(3),2,false)];
assert.deepEqual(hike[0],park.apron.at(-2));
assert(hike.slice(0,-1).some(p=>length(p,hike.at(-1))<1e-6),'Lake circuit must close');
const surface=samples(close(box));
for(let x=box[0][0];x<=box[2][0];x+=2)for(let z=box[0][1];z<=box[2][1];z+=2)surface.push([x,z]);
clear('recreationLand',surface,dry,1);
clear('parkCamera',samples(close(park.footprint.map(offset))),p=>site(origin(p)).gap,5.6+.27);
clear('recreationToLots',lots.flatMap(l=>samples(close(rect(l.pad)))),p=>-site(origin(p)).gap,1);
clear('recreationToSidewalks',walks,p=>-site(origin(p)).gap,5.4);
clear('approach',samples(park.access),dry,road.spurHalfWidth);
clear('annexPath',samples(park.apron),dry,road.trailHalfWidth);
clear('hike',samples(hike),dry,road.trailHalfWidth+1);
const pads=lots.map(l=>polygon(rect(l.pad)));
clear('hikeToLots',samples(hike),p=>Math.min(...pads.map(pad=>-pad(origin(p)).gap)),road.trailHalfWidth);
clear('hikeToStreets',samples(hike),p=>Math.min(...streets.map(s=>distance(p,s.loop))),5.4+road.trailHalfWidth);
// The whole 4 m wide trail must remain outside the protected housing strip.
clear('trailReservation',samples(hike),p=>road.publicStripZ[0]-p[1],road.trailHalfWidth);
clear('airfield',samples(close(rect([-56.9,-175.9,3.3,-88.1]))),dry,2);
clear('northApproach',samples(close(rect([-44,-300,-10,-175.9]))),dry,2);
clear('woodsBank',samples(close(rect([110.7,-84,230.7,60]))),gap,1);
clear('skyhill',samples(skyhill,.25),gap,2.35);
clear('gliderAirspaceProjection',samples(close(rect([229,-180,572,100]))),gap,0);
clear('academy',[[303,3.76,337,37.76],[305,-28.24,335,-7.24]].flatMap(b=>samples(close(rect(b)))),dry,1);
clear('beach',samples(close(ocean.coast)),p=>-gap(p),1);
clear('boatingBoundary',samples(close(sea.chart.limit),.2),p=>-gap(p),.1);
const boatWater=polygon(sea.chart.limit);
assert(rim.every(p=>boatWater(origin(p)).gap<0));
const radius=Math.hypot(...[0,2].map(i=>Math.max(-hull.hull_min[i],hull.hull_max[i])));
// The active helm keeps this entire disc inside the sailing polygon, for every heading.
// The old pre-platform example sails straight through today's fixed dock.
const deck=sea.ports.get('reef');
assert(sea.blocked({x:deck.x,z:deck.z+2,yaw:0,speed:0}));
assert.equal(sea.blocked(deck.mooring),'');
assert(gap(deck.center)<-radius-deck.radius);
const tracks=process.argv.indexOf('--helm');
if(tracks!==-1){
  const rows=readFileSync(process.argv[tracks+1],'utf8').trim().split(/\r?\n/).slice(1).map(row=>row.split(','));
  for(const name of ['willowbrook_cw','willowbrook_ccw','channel_reversal']){
    const poses=rows.filter(row=>row[0]===name);
    assert(poses.length>100);
    for(const [,,x,z,yaw] of poses){
      const p={x:+x,z:+z,yaw:+yaw,speed:0};
      assert.equal(sea.blocked(p),'');
      assert(sea.edge(p).gap>0);
    }
    clear(name,poses.map(r=>[+r[2],+r[3]]),p=>-gap(p),radius);
  }
}
for(const [key,points] of Object.entries(sea.chart.referenceLoops))
  clear(key+'TurningDisc',samples(close(points),.25),p=>-gap(p),radius);
const swim=[];
for(let j=0;j<ocean.nh;j++)for(let i=0;i<ocean.nw;i++){
  const x=i+ocean.nx,z=j+ocean.nz;
  if(z<=200&&ocean.water(x,z))swim.push([x,z]);
}
clear('northernSwimCells',swim,p=>-gap(p),Math.SQRT1_2);
const floorGaps=swim.filter(([x,z])=>{
  const u=x-ocean.reef[0],v=z-ocean.reef[1];
  return !Number.isFinite(ocean.floor(u*ocean.c+v*ocean.s,v*ocean.c-u*ocean.s));
});
assert.equal(floorGaps.length,0);
const trailMetres=hike.slice(1).reduce((a,b,i)=>a+length(b,hike[i]),0);
const span=[0,1].map(i=>Math.max(...rim.map(p=>p[i]))-Math.min(...rim.map(p=>p[i])));
const summary={version:source.version,span,trailMetres,homes:lots.length,datumY:road.datumY,first:growth[0],last:growth.at(-1),radius,tests};
console.log(JSON.stringify(process.argv.includes('--geometry')?
  {summary,source,rim,lakes,rivers,streets,lots,growth,hike,beach:ocean.coast,limit:sea.chart.limit}:summary,
  (_,v)=>typeof v==='number'?Math.round(v*1e5)/1e5:v,process.argv.includes('--geometry')?0:2));
