// node ocean_audit.mjs STAGE
import {loadSea,polygon,dt} from './helm_world.mjs';
import {Crossing} from './voyage_cross.mjs';
import {exitSide,reefPoint} from './ocean_entry.mjs';
import {OceanChart} from './ocean_chart.mjs';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
const folder=process.argv[2],fleet=new Crossing(loadSea(folder,true)),voyage=fleet.pier,sea=voyage.sea;
const g=new OceanChart(folder,sea),bad=[],dry=[],holes=[];
const pilot={},b={captain:pilot,sim:{}},w={sea,boats:new Set([b])};
pilot.boat=b;
const open=new Uint8Array(g.nw*g.nh),reasons={edge:0,rock:0,depth:0,dock:0};
let headingOK=0,examples=[],cells=0,mustMove=0;
let moveClear=0,water=0,boats=0,highest=-Infinity,lowest=0,joins=0,leaps=0;
const reef=(x,z)=>[g.c*(x-g.reef[0])+g.s*(z-g.reef[1]),g.c*(z-g.reef[1])-g.s*(x-g.reef[0])];
for(let j=0;j<g.nh;j++)for(let i=0;i<g.nw;i++){
 const x=i+g.nx,z=j+g.nz;
 if(!g.water(x,z))continue;
 const [u,v]=reef(x,z),y=g.floor(u,v);
 if(!Number.isFinite(y)||y>0)holes.push([x,z,y]);
 if(g.water(x,z)===3&&g.beach(x,z))leaps++;
 water++;highest=Math.max(highest,y);lowest=Math.min(lowest,y);
}
// W1 keeps the authored origins distinct from the Reef center and platform.
assert.deepEqual(g.snow,[-321,771,35]);
assert.deepEqual(g.reef,[-48.50362591448959,287.23208146918205,220]);
assert.deepEqual(sea.chart.reefCenter,[-145,312]);
assert.deepEqual(sea.ports.get('lantern').center,[94,453]);
const survey=JSON.parse(readFileSync(join(folder,'survey.json')));
assert.equal(survey.sea,-.16);
assert(Math.hypot(g.ladders.reef[0]-survey.launch[0],g.ladders.reef[1]-survey.launch[2])<.001);
for(const [x,z] of [...Object.values(g.ladders),[6,142.56],[-48.38093,142.598]]){
 const local=reefPoint(sea,x-g.deck.x,z-g.deck.z);
 const at=g.town(local.x,local.z);
 assert(Math.hypot(at.x-x,at.z-z)<1e-6);
 const snow=voyage.local({x,z}),point=voyage.world(snow.x,snow.z);
 assert(Math.hypot(point.x-x,point.z-z)<1e-6);
}
for(const [x,z] of [[6,142.56],[-48.38093,142.598]]){
 const dest=g.exit({x,z});
 assert(dest?.walk && dest.port==='home');
 const [a,b]=dest.walk;
 assert.equal(g.water(-5-a,144-b),0);
}
// Every 32 m tile edge at 1 m intervals including four-way corners.
for(let j=1;j<g.hh-1;j++)for(let i=1;i<g.hw-1;i++){
 const x=g.hx+i*2,z=g.hz+j*2;
 for(const [dx,dz] of [[1,0],[0,1]]){
  if((dx?x:z)%32)continue;
  for(const k of [0,1]){
    const a=x+dz*k,b=z+dx*k;
    assert(Math.abs(g.floor(a+dx*1e-7,b+dz*1e-7)-g.floor(a-dx*1e-7,b-dz*1e-7))<.00001);
    joins++;
  }
 }
}
for(let j=0;j<g.nh;j++)for(let i=0;i<g.nw;i++){
 const x=i+g.nx+.5,z=j+g.nz+.5;
 const p={x,z,speed:0,yaw:0};
 if(sea.edge(p).gap<0)continue;
 const [u,v]=reef(x,z),y=g.floor(u,v);
 let seen=false,available=false;
 for(let a=0;a<8;a++){
   p.yaw=a*Math.PI/4;
   if(sea.blocked(p))continue;
   boats++;
   b.sim.boat=p;
   seen=true;
   if(exitSide(w,pilot,false,g)){headingOK++;available=true;}
   else if(examples.length<4)examples.push([x,z,a]);
   if(!Number.isFinite(y)||y>-.5)dry.push([x,z,y]);
   if(![-1,1].some(side=>{
     const X=x+3.6*side*Math.cos(p.yaw),Z=z-3.6*side*Math.sin(p.yaw);
     return g.water(X,Z)&&g.floor(...reef(X,Z))<-.6;
   })) {
     // A safe exit can require repositioning. Keep the rider aboard until
     // clear of a dock or the outside edge. Never move a swimmer across rock.
     let found=false;
     for(let dz=-6;dz<=6&&!found;dz++)for(let dx=-6;dx<=6;dx++){
       if(!g.water(x+dx,z+dz)||Math.hypot(dx,dz)<3)continue;
       if(g.floor(...reef(x+dx,z+dz))<-.65){found=true;break;}
     }
     if(found)moveClear++;else bad.push([x,z,a]);
   }
 }
 if(seen)cells++;
 if(seen)open[j*g.nw+i]=available?2:1;
 if(seen&&!available){
   mustMove++;
   if(sea.edge(p).gap<1)reasons.edge++;
   else if(!g.water(x,z))reasons.rock++;
   else if(y>-2.95)reasons.depth++;
   else reasons.dock++;
 }
}
const reach=new Uint8Array(open.length),queue=[(284-g.nz)*g.nw-29-g.nx];
reach[queue[0]]=1;
for(const k of queue)for(const d of [1,-1,-g.nw,g.nw]){
 if(!open[k+d]||reach[k+d])continue;
 reach[k+d]=1;
 queue.push(k+d);
}
const step=new Int16Array(open.length).fill(-1);
const available=queue.filter(k=>open[k]===2);
const direct=available.length;
for(const k of available)step[k]=0;
let max=0;
for(const k of available)for(const d of [1,-1,-g.nw,g.nw]){
 if(!reach[k+d]||step[k+d]>=0)continue;
 step[k+d]=step[k]+1;
 max=Math.max(max,step[k+d]);
 available.push(k+d);
}
assert.equal(available.length,queue.length);
console.log(JSON.stringify({cells,headingOK,mustMove,examples,reasons,connected:queue.length,isolated:cells-queue.length,direct,reposition:queue.length-direct,maxSteps:max}));
assert(bad.every(([x,z])=>x>-160&&x< -140&&z>790&&z<830&&!g.water(x,z)),JSON.stringify(bad.slice(-4)));
console.log(JSON.stringify({water,highest,lowest,joins,leaps,boats,holes:holes.length,example:holes.slice(0,5),dry:dry.length,moveClear,isolatedPoses:bad.length,unsafe:bad.slice(0,6)}));
for(const [key,[x,z]] of Object.entries(g.ladders)){
 console.log(key,x,z,g.water(x,z),g.floor(...reef(x,z)));
 assert(g.water(x,z));
}
// The old 1 m flood reported two pockets. Audit each against continuous
// hull constraints. Omit yaw-dependent obstacles, opening MORE paths.
const pockets=[[],[]];
for(let i=0;i<open.length;i++)if(open[i]&&!reach[i]){
 const point={x:i%g.nw+g.nx+.5,z:Math.floor(i/g.nw)+g.nz+.5};
 pockets[open[i]-1].push(voyage.local(point));
 if(open[i]===1)assert(!g.water(point.x,point.z));
}
const basin=JSON.parse(readFileSync(new URL('./voyage_basin.json',import.meta.url)));
const rim=polygon(basin.rim),[left,right,front,top]=basin.marina;
const radius=Math.hypot(...[0,2].map(k=>Math.max(survey.hull_max[k],-survey.hull_min[k])));
const omit=new Set([...sea.routes.omit,...basin.runwayOmissions]);
const ice=[...survey.peaks.filter((_,i)=>!omit.has(i)),...survey.floes];
const quays=[sea.routes.marina,[-35,-128,4,13]];
function verifyPocket(points){
 if(!points.length)return;
 const origin=points[0],extent=13,size=.05,n=2*extent/size+1;
 for(const port of Object.values(fleet.ports)){
   const {x,z}=voyage.local(port);
   assert(Math.max(Math.abs(x-origin.x),Math.abs(z-origin.z))>extent+1,'Launch inside pocket test');
 }
 // A 14.5 m/s helm advances at most 24.2 cm in a tick. Even if an edge
 // crosses land, every point is within half a tick of a legal endpoint.
 // Add half a cell diagonal to include the nearest grid center as well.
 const margin=14.5*dt/2+Math.SQRT1_2*size+.0001;
 const free=new Uint8Array(n*n),outside=[];
 const rocks=ice.filter(([x,z,r])=>Math.hypot(origin.x-x,origin.z-z)<r+radius+2*extent);
 for(let j=0;j<n;j++)for(let i=0;i<n;i++){
   const x=origin.x+i*size-extent,z=origin.z+j*size-extent,k=i+n*j;
   const village=Math.abs(x)<185-margin&&Math.abs(z)<175-margin&&
     (rim({x,z}).gap>-5.5+margin||(x>left-6+margin&&x<right+6-margin&&z>front-6+margin&&z<top-margin));
   if(village||rocks.some(([u,v,r])=>Math.hypot(x-u,z-v)<radius+r-margin)||
      quays.some(([u,v,w,h])=>Math.abs(x-u)<radius+w/2-margin&&Math.abs(z-v)<radius+h/2-margin)){
     assert(sea.blocked({...voyage.world(x,z),yaw:0}),'Audit obstacle differs from host');
     continue;
   }
   if(i&&j&&i<n-1&&j<n-1)free[k]=1;
   else outside.push(k);
 }
 for(const k of outside)for(const d of [-n-1,-n,-n+1,-1,1,n-1,n,n+1]){
   const to=k+d;
   if(free[to]&&Math.abs(k%n-to%n)<=1){free[to]=0;outside.push(to);}
 }
 for(const p of points){
   const i=Math.round((p.x-origin.x+extent)/size),j=Math.round((p.z-origin.z+extent)/size);
   assert(i>0&&j>0&&i<n-1&&j<n-1&&free[i+n*j], 'Open path to isolated hull position');
 }
}
for(const points of pockets)verifyPocket(points);
assert(max<=1);
console.log(JSON.stringify({isolatedNoExit:pockets[0].length,isolatedWithExit:pockets[1].length,
  hullFloodSpacing:.05,allPortsOutside:true,surveyRoundTrips:true}));
assert(boats>4000000&&water>520000&&leaps>50&&!dry.length&&!holes.length);
