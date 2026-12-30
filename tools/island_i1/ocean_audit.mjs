// node ocean_audit.mjs STAGE
import {loadSea} from './helm_world.mjs';
import {Crossing} from './voyage_cross.mjs';
import {exitSide} from './ocean_entry.mjs';
import {OceanChart} from './ocean_chart.mjs';
import assert from 'node:assert/strict';
const folder=process.argv[2],sea=new Crossing(loadSea(folder,true)).pier.sea;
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
assert(boats>4000000&&water>520000&&leaps>50&&!dry.length&&!holes.length);
