// node bake_ocean.mjs STAGE OUTPUT.json. Shared chart for the connected preview.
// One byte per metre of navigation, signed cm every 2 m in the Reef frame.
// The client expands only small, nearby meshes. No serialized player state.
import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {deflateSync} from 'node:zlib';
import {loadSea,polygon} from './helm_world.mjs';
import {Crossing} from './voyage_cross.mjs';
import {strict as assert} from 'node:assert';
const [, ,stage,path]=process.argv;
const read=k=>JSON.parse(readFileSync(join(stage,k+'.json')));
const sea=new Crossing(loadSea(stage,true)).pier.sea;
const {chart,ports}=sea,basin=read('voyage_basin'),survey=read('survey');
const coast=polygon(read('coast')),snow=polygon(basin.rim);
const [ox,oz,deg]=chart.reef, c=Math.cos(deg*Math.PI/180),s=Math.sin(deg*Math.PI/180);
const [sx,sz,angle]=chart.snow,C=Math.cos(angle*Math.PI/180),S=Math.sin(angle*Math.PI/180);
const quay=(x,z)=>[sx+C*x-S*z,sz+S*x+C*z];
const rect=(x,z,[a,b,w,h])=>Math.max(Math.abs(x-a)-w/2,Math.abs(z-b)-h/2);
const omitted=new Set([...sea.routes.omit,...basin.runwayOmissions]);
const rocks=[...survey.peaks.flatMap(([x,z,r],i)=>omitted.has(i)?[]:[[x,z,basin.peakRadii[i]??r]]),
  ...survey.floes,...survey.supports.map(([x,,z])=>[x,z,2.2])];
const piers=Object.values(sea.routes.fixed);
const reef=ports.get('reef'),lantern=ports.get('lantern');
const snowLadder=quay(-39.4,-149.5);
const ladders={snow:snowLadder,lantern:[94,412.5],home:[-37,156.5],reef:[reef.x,reef.z+29]};
const ease=t=>t<=0?0:t>=1?1:t*t*(3-2*t);
function shore(x,z){
  let beach=200,stone=200,post=200,ice=200;
  if(Math.abs(x)<125&&z<210){
    beach=-coast({x,z}).gap;
    for(const p of piers)post=Math.min(post,rect(x,z,p));
  }
  if(z>480&&x<10){
    const u=C*(x-sx)+S*(z-sz),v=C*(z-sz)-S*(x-sx);
    ice=Math.min(-snow({x:u,z:v}).gap,rect(u,v,[-36,-102.5,40,45]));
    for(const [a,b,r] of rocks)ice=Math.min(ice,Math.hypot(u-a,v-b)-r);
    for(const p of [sea.routes.marina,[-35,-128,4,13],basin.finger])post=Math.min(post,rect(u,v,p));
  }
  stone=Math.min(ice,Math.hypot(x-lantern.center[0],z-lantern.center[1])-lantern.radius);
  post=Math.min(post,rect(x,z,[94,419,5,10]),rect(x,z,[reef.x,reef.z+12.5,5,15]),
    Math.hypot(x-reef.x,z-reef.center[1])-8);
  return {beach,stone,post};
}
const nx=-704,nz=32,nw=1056,nh=1120;
const mask=Buffer.alloc(nw*nh);
let water=0;
for(let z=nz;z<nz+nh;z++)for(let x=nx;x<nx+nw;x++){
  const edge=sea.edge({x,z,yaw:0,speed:0}).gap;
  if(edge<0)continue;
  const {beach,stone,post}=shore(x,z);
  if(Math.min(beach,stone,post)<.38&&!(Math.abs(x-reef.x)<1.5&&z===274))continue;
  // 1 sea, 2 return cue, 3 gentle surf, 4 cliff. Piers take precedence.
  mask[(z-nz)*nw+x-nx]=edge<10?2:beach<=3.2&&post>3.5?3:stone<4?4:1;
  water++;
}
// Keep only the connected component at the platform. Marking by flood fill
// also prevents new land additions from opening isolated spawn pockets.
const queue=new Int32Array(mask.length);
queue[0]=(284-nz)*nw-29-nx;
let end=1;
mask[queue[0]]|=128;
for(let i=0;i<end;i++){
  for(const j of [queue[i]-1,queue[i]+1,queue[i]-nw,queue[i]+nw]){
    if(mask[j]&&mask[j]<128){mask[j]|=128;queue[end++]=j;}
  }
}
for(let i=0;i<mask.length;i++)mask[i]=mask[i]&128?mask[i]&127:0;
// Same nine sheet extents as ocean_survey.mjs. Keep all original detail,
// including the trench, instead of covering it with a second shallow plane.
const sheets=[[-64,-84,128,108],[-80,-180,4,-84],[4,-132,152,-84],[0,-258,166,-108],
 [115,-147,275,24],[-203,-320,87,-225],[-158,-226,-78,-74],[-78,-226,10,-178],[-78,-86,10,-74]];
function gap(x,z){
  let d=1000;
  for(const [l,t,r,b] of sheets)d=Math.min(d,Math.hypot(Math.max(0,l-x,x-r),Math.max(0,t-z,z-b)));
  return d;
}
const bed=(x,z)=>x>0&&z<=-108?-30-30*ease((x-12)/28)*ease((-z-132)/30)*ease((z+224)/28):
  -6.4-Math.max(0,Math.min(22,8-z))*.5-Math.max(0,Math.min(30,-30-z))*.42;
const hx=-896,hz=-1088,hw=833,hh=897;
const heights=Buffer.alloc(hw*hh*2),original=Buffer.alloc(hw*hh);
const ridges=[[35,216],[49,373],[-215,547],[-441,501],[-99,823],[210,524]];
for(let j=0;j<hh;j++)for(let i=0;i<hw;i++){
  const x=hx+2*i,z=hz+2*j,k=j*hw+i;
  const X=ox+c*x-s*z,Z=oz+s*x+c*z;
  if(X<nx-96||Z<nz-96||X>nx+nw+96||Z>nz+nh+96)continue;
  const {beach,stone}=shore(X,Z),d=gap(x,z);
  const ledge=ease((Math.sin(.043*x+.4*Math.sin(z*.044))+.27*Math.cos(.086*z)-.3)*3);
  let y=-14.5-1.9*ledge+.8*Math.sin(.105*x+.5*Math.cos(z*.18))+.62*Math.cos(.083*z-.022*x);
  for(const [a,b] of ridges)y+=4.4*ease(1-Math.hypot((X-a)/13,(Z-b)/5));
  y=bed(x,z)+(y-bed(x,z))*ease(d/38);
  if(d>0)y=Math.max(y,Math.min(.48,-.24-beach*.41),Math.min(1.5,-.4-stone*1.36));
  heights.writeInt16LE(Math.round(y*100),2*k);
  original[k]=sheets.some(([l,t,r,b])=>x>=l&&z>=t&&x+2<=r&&z+2<=b)?1:0;
}
const pack=b=>deflateSync(b,{level:9}).toString('base64');
const doc={reef:chart.reef,snow:chart.snow,ladders,nx,nz,nw,nh,hx,hz,hw,hh,
  mask:pack(mask),bed:pack(heights),original:pack(original)};
assert(end>520000);
writeFileSync(path,JSON.stringify(doc)+'\n');
console.log({connected:end,isolated:water-end,ladders,bytes:JSON.stringify(doc).length});
