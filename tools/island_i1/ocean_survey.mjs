// O1 read-only survey. Run from the repo with node tools/island_i1/ocean_survey.mjs STAGE OUTPUT.
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {join, resolve} from 'node:path';
import {createHash} from 'node:crypto';
import assert from 'node:assert/strict';
import {loadSea,polygon} from './helm_world.mjs';
import {Crossing} from './voyage_cross.mjs';

const [, , stage, out] = process.argv;
assert(stage && out && resolve(stage)!==resolve(out), 'Supply a preview stage and separate output directory');
const source = name => readFileSync(new URL(name,import.meta.url),'utf8');
const hashes = {};
function read(name) {
  const raw = readFileSync(join(stage,name+'.json'));
  hashes[name] = createHash('sha256').update(raw).digest('hex');
  return JSON.parse(raw);
}
const survey=read('survey'), coast=read('coast'), basin=read('voyage_basin'), routes=read('routes');
for (const name of ['geography','voyage_basin','voyage_ports'])
  assert.deepEqual(read(name), JSON.parse(source(name+'.json')), 'Stale stage '+name);
const compact={...routes};
delete compact.paths;
assert.deepEqual(read('connected_routes'),compact,'Different client and host geometry');
const {sea}=new Crossing(loadSea(stage,true)).pier; // Includes Voyage's concave Snowbell shore.
const {chart,ports}=sea;
assert.deepEqual(chart.snow,[-321,771,35]);
assert.deepEqual(chart.reef,[-48.50362591448959,287.23208146918205,220]);
const platform=ports.get('reef'), key=ports.get('lantern');
const angle=degrees=>degrees*Math.PI/180;
function frame([ox,oz,yaw]){
  const c=Math.cos(angle(yaw)),s=Math.sin(angle(yaw));
  return {
    town:([u,v])=>[ox+c*u-s*v,oz+s*u+c*v],
    local:([x,z])=>[c*(x-ox)+s*(z-oz),c*(z-oz)-s*(x-ox)]
  };
}
const reef=frame(chart.reef), snow=frame(chart.snow);
const point=([x,z],yaw=0)=>({x,z,yaw,speed:0});
const pair=({x,z})=>[x,z];
const rect=([l,t,r,b])=>[[l,t],[r,t],[r,b],[l,b]];
const box=([x,z,w,d])=>rect([x-w/2,z-d/2,x+w/2,z+d/2]);
const dist=([x,z],[u,v])=>Math.hypot(x-u,z-v);
const rules=file=>JSON.parse(source('../../game/network/browser/'+file+'.json'));
const bounds=([a,b,c,d])=>[a,c,b,d];
assert.deepEqual(routes.zones,[[-58,-78,58,72],[58,-108,116,24],[-116,-234,0,-78],
  bounds(rules('reef_deep').bounds),bounds(rules('reef_events').sound)]);
const playable=([x,z])=>routes.zones.some(([l,t,r,b])=>x>=l-1e-8&&x<=r+1e-8&&z>=t-1e-8&&z<=b+1e-8);
// XZ footprints from reef-sand.glb and the end-exclusive quad loops in the respective art builders.
// Sunken City skips a rectangular patch occupied by the cavern floor.
const floors={
  sand:[-64,-84,128,108], cavern:[-80,-180,4,-84], canyon:[4,-132,152,-84],
  deep:[0,-258,166,-108], sound:[115,-147,275,24], nursery:[-203,-320,87,-225],
  cityWest:[-158,-226,-78,-74],cityNorth:[-78,-226,10,-178],citySouth:[-78,-86,10,-74]
};
const sheets=Object.values(floors);
const covered=([x,z])=>sheets.some(([l,t,r,b])=>x>=l-1e-8&&x<=r+1e-8&&z>=t-1e-8&&z<=b+1e-8);
const ribs=JSON.parse(source('../../game/scuba/cavern_art.gd').split('const RIBS:=')[1].split(']]')[0]+']]');
const roof=[...ribs.map(([x,z,w])=>[x-w-.4,z]),...ribs.map(([x,z,w])=>[x+w+.4,z]).reverse()].map(reef.town);
const wreck=survey.kestrel.map(([x,,z])=>[x,z]);
const deck=platform.center, ladder=[survey.launch[0],survey.launch[2]];
assert(dist(reef.town([-6.8,22.4]),ladder)<.001);
assert(dist([deck[0],deck[1]+8],ladder)<.001);
const posts=[];
for (const side of [-1,1]){
  for (const z of side<0?[5.5,12.5]:[5.5,9,12.5])
    posts.push([platform.x+side*2.37,platform.z+z,.24]);
  posts.push([ladder[0]+side*.64,ladder[1],.1]);
  for(let z=5;z<key.center[1]-key.z-key.radius+4;z+=4)
    posts.push([key.x+side*2.32,key.z+z+.25,.18]);
}
const docks=Object.fromEntries(Object.entries(routes.fixed).map(([k,r])=>[k,box(r)]));
for(const d of ports.values())
  docks[d.id]=rect([d.x-2.5,d.z+5,d.x+2.5,d.center[1]]);
for(const [k,r] of Object.entries({quay:routes.marina,walk:[-35,-128,4,13],finger:basin.finger}))
  docks[k]=box(r).map(snow.town);
const pool=rect([platform.x-3.95,ladder[1],platform.x+3.95,platform.z+35.04]);
const omit=new Set([...routes.omit,...basin.runwayOmissions]);
const peaks=survey.peaks.flatMap(([x,z,r],i)=>omit.has(i)?[]:[[...snow.town([x,z]),basin.peakRadii[i]??r]]);
const ice=survey.floes.map(([x,z,r])=>[...snow.town([x,z]),r]);
const supports=survey.supports.map(([x,,z])=>[...snow.town([x,z]),2.2]);
const [l,r,t,b]=basin.marina;
const land={beach:coast,snow:basin.rim.map(snow.town),ramp:rect([l,t,r,b]).map(snow.town)};
const circles=[...peaks,...ice,...supports,[...key.center,key.radius],[...deck,platform.radius]];
// All static radial and polygon setbacks exceed 3.6 m + a 1 m swimmer margin.
// Only heading-dependent piers and the roped swim lane need individual side checks.
// A failed check is a reserved area, not proof of a collision.
const offset=3.6, margin=1;
const hullRadius=Math.hypot(...[0,2].map(i=>Math.max(-survey.hull_min[i],survey.hull_max[i])));
assert(hullRadius>offset+margin && offset+margin<5.5);
const checkRects=Object.entries({...docks,pool}).map(([name,[a,u,,v]])=>{
  const yaw=Math.atan2(u[1]-a[1],u[0]-a[0]),c=Math.cos(yaw),s=Math.sin(yaw);
  const w=dist(a,u),h=dist(a,v);
  return {name,origin:a,near:([x,z],radius)=>{
    const dx=x-a[0],dz=z-a[1],i=dx*c+dz*s,j=dz*c-dx*s;
    return Math.max(0,-i,i-w)**2+Math.max(0,-j,j-h)**2<=radius**2;
  }};
});
const nearby=p=>checkRects.filter(d=>d.near(p,offset+margin));
function exits(p,yaw,near=nearby(p)){
  return [-1,1].map(sign=>{
    const q=[p[0]+sign*offset*Math.cos(yaw),p[1]-sign*offset*Math.sin(yaw)];
    return near.filter(d=>d.near(q,margin)).map(d=>d.name).join('+');
  });
}
const legal=(p,yaw)=>sea.edge(point(p,yaw)).gap>=0&&!sea.blocked(point(p,yaw));
const A=[ladder[0],ladder[1]+10], B=[52,A[1]];
const crossing=x=>[A[0]+(x-reef.local(A)[0])/(reef.local([A[0]+1,A[1]])[0]-reef.local(A)[0]),A[1]];
const edge=crossing(-58), seam=crossing(-64);
assert(playable(reef.local(A))&&!covered(reef.local(B))&&!playable(reef.local(B)));
assert(A[0]<edge[0]&&edge[0]<seam[0]&&seam[0]<B[0]);
const sand=coast.find(([x,z])=>x>31&&x<32&&z>139);
assert(sand);
const beach=[sand[0],sand[1]+12];
const stations={ladder,A,edge,seam,B,beach,sand,lantern:[key.x+35,key.center[1]],snow:snow.town([-35,-163]),open:[40,550],outer:[305,478]};
const bearings=[0,45,90,135,180,225,270,315];
const stops=Object.entries(stations).map(([name,p])=>({
  name,town:p,local:reef.local(p),swim:playable(reef.local(p)),floor:covered(reef.local(p)),
  headings:bearings.filter(y=>legal(p,angle(y))),twoSides:bearings.filter(y=>legal(p,angle(y))&&!exits(p,angle(y)).some(Boolean))
}));
const berth=pair(platform.mooring);
const lines={approach:[berth,[berth[0],243],[-62,259],[A[0]-40,A[1]],A],cross:[A,B],return:[A,ladder],shore:[B,beach]};
function trace(path){
  let samples=0,blocked=0,minEdge=Infinity;
  for(let i=1;i<path.length;i++){
    const p=path[i-1],q=path[i],n=Math.ceil(dist(p,q)*4);
    const yaw=Math.atan2(q[0]-p[0],q[1]-p[1]);
    for(let j=0;j<=n;j++){
      const pos=p.map((x,k)=>x+(q[k]-x)*j/n);
      samples++;
      minEdge=Math.min(minEdge,sea.edge(point(pos,yaw)).gap);
      if(!legal(pos,yaw)) blocked++;
    }
  }
  return {samples,blocked,minEdge};
}
const traces=Object.fromEntries(Object.entries(lines).map(([k,p])=>[k,trace(p)]));
assert.equal(traces.cross.blocked+traces.shore.blocked,0);
assert.equal(traces.approach.blocked,0);
assert(stops.filter(s=>!['sand','ladder'].includes(s.name)).every(s=>s.headings.length));
assert(!exits(A,Math.PI/2)[0] && exits(A,Math.PI/2)[1]==='pool');
assert(stops.find(s=>s.name==='B').twoSides.length===8);

const min=i=>Math.floor(Math.min(...chart.limit.map(p=>p[i])))-1;
const max=i=>Math.ceil(Math.max(...chart.limit.map(p=>p[i])))+1;
const beachPoly=polygon(coast);
const contact={swim:{},floor:{}};
function obstruction(p){
  if(p[1]<59.8)return 'mainland';
  if(p[1]<180&&Math.abs(p[0])<100&&beachPoly(point(p)).gap>=0)return 'sand';
  if(dist(p,key.center)<=key.radius)return 'key';
  if(dist(p,deck)<=8)return 'deck';
  return checkRects.find(d=>d.near(p,1e-8))?.name;
}
const x0=min(0),z0=min(1),width=max(0)-x0,height=max(1)-z0;
const cells=new Uint8Array(width*height), reach=new Uint8Array(cells.length);
const stats={polygon:0,stops:0,reef:0,reefBlocked:0,reefOutside:0,reefMissing:0,skirt:0,
  plain:0,exceedsPose:0,headings:0,one:0,neither:0,disjoint:0};
const issues=['x,z,heading_deg,minus_side_reserved,plus_side_reserved'];
const directions=bearings.map(angle);
function log(p,yaw,near,rows){
  const [a,b]=exits(p,yaw,near);
  if(a&&b)assert(a==='pool'&&b==='pool','New double conflict outside the swim lane');
  if(a||b)rows.push([...p,Math.round(yaw*180/Math.PI),a,b].join(','));
  return a&&b?2:a||b?1:0;
}
// Sample at 1 m cell centres. Store heading masks for every legal centre.
// Bits 0..7 are yaw 0,45,...315. Each row runs west to east.
for(let i=0;i<cells.length;i++){
  const x=x0+i%width+.5,z=z0+Math.floor(i/width)+.5;
  const p=[x,z],q=point(p),uv=reef.local(p);
  const gap=sea.edge(q).gap, swim=playable(uv), floor=covered(uv);
  if(swim&&!floor) stats.reefMissing++;
  if(swim||floor){
    const name=obstruction(p);
    if(name)for(const counts of [swim&&contact.swim,floor&&contact.floor])
      if(counts)counts[name]=(counts[name]||0)+1;
  }
  if(gap>=-hullRadius)stats.polygon++;
  else if(swim)stats.reefOutside++;
  if(gap>=0){
    const near=nearby(p);
    for(const [id,yaw] of directions.entries()){
      q.yaw=yaw;
      if(sea.blocked(q))continue;
      cells[i]|=1<<id;
      stats.headings++;
      if(near.length){
        const lost=log(p,yaw,near,issues);
        if(lost===1)stats.one++;
        if(lost===2)stats.neither++;
      }
    }
  }
  if(!cells[i]){if(swim)stats.reefBlocked++;continue;}
  stats.stops++;
  if(swim)stats.reef++;
  else if(floor)stats.skirt++;
  else stats.plain++;
  if(uv.some(v=>Math.abs(v)>240))stats.exceedsPose++;
}
const index=([x,z])=>Math.floor(x)-x0+(Math.floor(z)-z0)*width;
const queue=[index(A)];
assert(cells[queue[0]]);
reach[queue[0]]=1;
for(let j=0;j<queue.length;j++){
  for(const d of [-1,1,-width,width]){
    const k=queue[j]+d;
    if(cells[k]&&!reach[k]){reach[k]=1;queue.push(k);}
  }
}
stats.disjoint=stats.stops-queue.length;
assert.equal(stats.stops,stats.plain+stats.skirt+stats.reef);
assert.equal(stats.reefMissing+stats.reefOutside,0);
assert.deepEqual([stats.stops,stats.reef,stats.skirt,stats.plain],[525678,64338,70817,390523],
  'Review O1 coverage before reusing the report with changed geography');
for(const s of stops)s.linked=!!reach[index(s.town)];
const isolated=[];
for(let j=0;j<cells.length;j++)if(cells[j]&&!reach[j])isolated.push([x0+j%width+.5,z0+Math.floor(j/width)+.5]);
// Extra 25 cm sweep near piers and ropes, including yaw between the compass points.
const close=[issues[0]], seen=new Set(),both=[];
const dense={poses:0,one:0,neither:0};
for(const poly of [...Object.values(docks),pool]){
  const lo=i=>Math.floor(Math.min(...poly.map(p=>p[i]))-5);
  const hi=i=>Math.ceil(Math.max(...poly.map(p=>p[i]))+5);
  for(let x=lo(0);x<=hi(0);x+=.25)for(let z=lo(1);z<=hi(1);z+=.25){
    const p=[x,z],id=p.join(',');
    if(seen.has(id))continue;
    seen.add(id);
    const near=nearby(p);
    if(!near.length||sea.edge(point(p)).gap<0)continue;
    for(let y=0;y<360;y+=15){
      if(sea.blocked(point(p,angle(y))))continue;
      dense.poses++;
      const lost=log(p,angle(y),near,close);
      if(lost===1)dense.one++;
      if(lost===2){dense.neither++;both.push([x,z,y]);}
    }
  }
}
// Are the isolated metre cells artifacts of rounding? Look for an escape to a
// connected centre with quarter-metre steps. A real helm path still needs turns.
function refine(seed){
  const key=([x,z])=>x*4+z*4*10000;
  const seen=new Set([key(seed)]), todo=[seed];
  for(let j=0;j<todo.length;j++){
    const [x,z]=todo[j];
    if(Math.abs(x%1)===.5&&Math.abs(z%1)===.5&&reach[index([x,z])])return true;
    for(const p of [[x-.25,z],[x+.25,z],[x,z-.25],[x,z+.25]]){
      if(seen.has(key(p)))continue;
      seen.add(key(p));
      if(sea.edge(point(p)).gap>=0&&directions.some(y=>!sea.blocked(point(p,y))))todo.push(p);
    }
  }
  return false;
}
let finerLinked=0;
for(const p of isolated){
  // A connected metre island can have several components at finer resolution.
  if(refine(p))finerLinked++;
}
stats.finerLinked=finerLinked;
assert(both.every(([x,z,y])=>legal([x,z+5],angle(y))&&!exits([x,z+5],angle(y)).some(Boolean)));
const moorings={home:[-48,151,180],snow:[...snow.town([-35,-145]),-35]};
for(const port of ports.values())moorings[port.id]=[...pair(port.mooring),0];
const berthTests=Object.entries(moorings).map(([name,[x,z,y]])=>({
  name,x,z,y,legal:legal([x,z],angle(y)),reserved:exits([x,z],angle(y))
}));
assert(berthTests.every(s=>s.legal&&s.reserved.filter(Boolean).length===1));
assert(stops.filter(s=>s.headings.length).every(s=>s.linked));
const data={hashes,chart,seaLevel:survey.sea,hullRadius,contact,both,stats,dense,stops,traces,lines,berthTests,
  docks,posts,deck,pool,land,circles,ribs,roof,wreck,zones:routes.zones.map(r=>rect(r).map(reef.town)),
  floors,skirts:Object.values(floors).map(r=>rect(r).map(reef.town)),isolated,
  grid:{x0,z0,width,height,encoding:'base64 yaw mask, bit n = n * 45 degrees from +Z toward +X, row-major 1 m cell centres'}};
const json=o=>JSON.stringify(o,(_,v)=>typeof v==='number'?Math.round(v*1e6)/1e6:v);
mkdirSync(out,{recursive:true});
const write=(name,text)=>writeFileSync(join(out,name),text+'\n');
write('survey.json',json({...data,mask:Buffer.from(cells).toString('base64')}));
write('sides.csv',issues.join('\n'));
write('pier-detail.csv',close.join('\n'));
console.log(stats,dense,contact);
const report=source('ocean_chart.html');
assert(report.includes('/*SURVEY*/null'));
write('index.html',report.replace('/*SURVEY*/null',()=>json({...data,mask:Buffer.from(cells).toString('base64')})));
