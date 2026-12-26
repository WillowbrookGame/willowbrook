import {readFileSync} from 'node:fs';

const route=JSON.parse(readFileSync(new URL('./reef_turtle.json',import.meta.url),'utf8'));
const stops=[route.turtle,route.looseEnd,route.loop,route.flipper,route.cove];

export function turtleStep(profile){
 const step=profile.turtleStep;
 return Number.isInteger(step)&&step>=0&&step<=stops.length?step:0;
}

// Personal checkpoints only. Never broadcast one player's rescue to the crew.
export function helpTurtle(accounts,p,step,now){
 if(p.zone!=='reef'||!Number.isInteger(step)||step<0||step>=stops.length)return false;
 const previous=turtleStep(p.profile);
 if(previous===step+1)return true; // Acknowledgement lost after saving.
 if(previous!==step||!(now-p.updated<=2500))return false;
 const [x,y,z]=stops[step];
 // Allow for one movement packet in transit while swimming at full speed.
 if(!(Math.hypot(x-p.x,y-p.y,z-p.z)<=route.reach+1.0))return false;
 p.profile.turtleStep=step+1;
 try{accounts.save();return true;}
 catch{
  // A failed backup can follow a successful atomic profile write.
  try{
   const saved=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[p.profile.username];
   if(saved?.turtleStep===step+1)return true;
  }catch{}
  p.profile.turtleStep=previous;
  return false;
 }
}
