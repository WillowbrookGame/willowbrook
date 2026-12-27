import {readFileSync} from 'node:fs';

const {rooms,height,reach}=JSON.parse(readFileSync(new URL('./reef_prisms.json',import.meta.url)));
const dirs=[[1,0],[1,1],[0,1],[-1,1],[-1,0],[-1,-1],[0,-1],[1,-1]];
// Each mirror has eight distinct tangent angles. The upper bits select the hall.
export function prismLog(profile){
 const n=profile.prismLog??0,room=rooms[n>>9];
 return Number.isInteger(n)&&n>=0&&n<=1536&&(n===1536||(n&511)<8**room.mirrors.length)?n:0;
}

function lit(room,angles){
 const {mirrors,targets,source,prism}=room;
 const stops=[...mirrors,...targets,source,...(prism?[prism]:[])];
 const lights=new Set(),seen=new Set(),touched=new Set();
 const pending=[[source,room.direction]];
 while(pending.length){
  const [start,dir]=pending.pop(),[dx,dz]=dirs[dir];
  let index=-1,best=Infinity;
  for(const [i,[x,z]] of stops.entries()){
   const a=x-start[0],b=z-start[1],dist=a*dx+b*dz;
   if(a*dz===b*dx&&dist>0&&dist<best){best=dist;index=i;}
  }
  const key=index*8+dir;
  if(index<0||seen.has(key))continue;
  seen.add(key);
  if(index<mirrors.length){
   // A 22.5 degree rotation of the reflecting plane turns a ray by 45.
   const tilt=room.start[index]+((angles>>(3*index))&7);
   touched.add(index);
   pending.push([mirrors[index],(tilt-dir+8)%8]);
  }else if(index<mirrors.length+targets.length)lights.add(index);
  else if(stops[index]===prism&&dir===6)pending.push([prism,0],[prism,4]);
 }
 return lights.size===targets.length&&touched.size===mirrors.length;
}

export function turnMirror(accounts,p,m,now){
 const old=prismLog(p.profile),index=old>>9,room=rooms[index];
 if(p.zone!=='reef'||p.seaScooter||!room||!(now-p.updated<=2500)||m.previous!==old||
    (p.profile.prismLog!=null&&p.profile.prismLog!==old)||!Number.isInteger(m.mirror)||
    !room.mirrors[m.mirror]||![1,-1].includes(m.turn))return false;
 const [x,z]=room.mirrors[m.mirror];
 if(!(Math.hypot(p.x-x-room.center[0],p.y-height,p.z-z-room.center[1])<=reach+.55))return false;
 const shift=3*m.mirror,angle=(((old>>shift)&7)+m.turn+8)%8;
 let next=(old&~(7<<shift))|(angle<<shift);
 const complete=lit(room,next);
 if(complete)next=(index+1)<<9;
 const stars=p.profile.stars+(complete?room.stars:0);
 if(!Number.isSafeInteger(stars))return false;
 const previous={prismLog:p.profile.prismLog,stars:p.profile.stars};
 Object.assign(p.profile,{prismLog:next,stars});
 try{accounts.save();}
 catch{
  let disk;
  try{disk=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[p.profile.username];}catch{}
  if(disk?.prismLog!==next||disk?.stars!==stars){
   Object.assign(p.profile,previous);
   return false;
  }
 }
 return true;
}
