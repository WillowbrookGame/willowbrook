import {readFileSync} from 'node:fs';

const route=JSON.parse(readFileSync(new URL('./reef_turtle.json',import.meta.url),'utf8'));
const {stops}=route;

export function turtleStep(profile){
 const step=profile.turtleStep;
 return Number.isInteger(step)&&step>=0&&step<stops.length?step:0;
}

// Personal checkpoints only. Never broadcast one player's rescue to the crew.
export function helpTurtle(accounts,p,step,now){
 if(p.zone!=='reef'||!Number.isInteger(step)||step<0||step>=stops.length)return false;
 const {point:[x,y,z],next,reach}=stops[step];
 if(step===next)return false;
 const previous=turtleStep(p.profile);
 if(previous===next)return true; // Acknowledgement lost after saving.
 if(previous!==step||!(now-p.updated<=2500))return false;
 // The loose float must actually reach the bottom. Other mechanics are local
 // like flight lessons. Only accept the next checkpoint at the right site.
 if(step===1&&p.y> -4.25)return false;
 const height=step===1?-5:y;
 if(!(Math.hypot(x-p.x,height-p.y,z-p.z)<=reach+1.0))return false;
 p.profile.turtleStep=next;
 try{accounts.save();return true;}
 catch{
  // A failed backup can follow a successful atomic profile write.
  try{
   const saved=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[p.profile.username];
   if(saved?.turtleStep===next)return true;
  }catch{}
  p.profile.turtleStep=previous;
  return false;
 }
}
