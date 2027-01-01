import {readFileSync} from 'node:fs';
const rules=JSON.parse(readFileSync(new URL('./dive_styles.json',import.meta.url),'utf8'));

const original='00000';
function allowed(look,dives){
 return typeof look==='string'&&/^[012]{5}$/.test(look)&&[...look].every((choice,i)=>rules.unlock[i][choice]<=dives);
}
export function diveStyle(profile){
 const {dives=0,look=original}=profile?.diveStyle??{};
 if(!Number.isSafeInteger(dives)||dives<0||!allowed(look,dives))return null;
 return {dives,look};
}
export function lightLimit(profile){
 const dives=diveStyle(profile)?.dives??0;
 return 2+rules.unlock[5].slice(1).filter(goal=>goal<=dives).length;
}

// Track one continuous reef visit per connection. A pause, a jump between
// locations or another diver's movement never supplies the missing distance.
// Only the host supplies an ocean ticket. Older standalone dives retain
// their own movement rules. The waterline is at -0.35 in the Reef scene.
export function observeDive(p,pose,now,ticket=null){
 if(pose.zone!=='reef'){delete p.diveTrip;return;}
 if(p.zone!=='reef'||!p.diveTrip||p.diveTrip.ticket!==ticket){
  p.diveTrip={meters:0,logged:false,ticket};
 }
 else{
  if(ticket!==null && (!p.profile.platformGear||!p.profile.diveIntroduction||
     p.y>-.85||pose.y>-.85||pose.stroke!==true||!pose.moving||
     pose.seaScooter||p.seaScooter||p.aboard))return;
  accumulate(p.diveTrip,p,pose,now,ticket===null?rules.maxSpeed:6,pose.y-p.y);
 }
}

function accumulate(trip,p,pose,now,speed,vertical){
 const dt=(now-p.updated)/1000;
 const distance=Math.hypot(pose.x-p.x,vertical,pose.z-p.z);
 if(dt>0&&dt<=2&&distance<=speed*dt+1)
  trip.meters=Math.min(rules.meters,trip.meters+Math.min(distance,speed*dt));
}

// Mainland swimming stays in Town. Never expose Reef tasks at a projected
// coordinate, or count the bobbing of the avatar as underwater travel.
export function observeCoast(store,p,pose,now){
 const profile=p.profile;
 if(!profile.diveIntroduction||!profile.platformGear){delete p.coastTrip;return;}
 if(pose.coastDepth!=null){
  if(p.coastDepth==null)p.coastTrip={meters:0,logged:false};
  else if(p.coastTrip&&p.coastDepth>=.85&&pose.coastDepth>=.85&&pose.moving&&pose.stroke)
   accumulate(p.coastTrip,p,pose,now,6,pose.coastDepth-p.coastDepth);
  return;
 }
 const trip=p.coastTrip;
 delete p.coastTrip;
 if(!trip||trip.logged||trip.meters<rules.meters)return;
 const style=diveStyle(profile);
 if(!style||!Number.isSafeInteger(style.dives+1))return;
 style.dives++;
 return saveStyle(store,profile,style,trip);
}

export function styleRequest(store,p,m,now){
 const profile=p.profile,style=diveStyle(profile);
 const fail=text=>({ok:false,text});
 if(!style)return fail('Could not read your dive log.');
 if(Object.keys(m).some(k=>!['type','action','operation','look'].includes(k)))
  return fail('Choose a dive locker option.');
 const logging=m.operation==='return';
 if(logging){
  if(p.zone!=='reef'||!p.diveTrip||m.look!==undefined||now-p.updated>2500)return fail('Return from the reef to log a dive.');
  if(p.diveTrip.logged)return {ok:true,text:'Dive already logged.'};
  if(p.diveTrip.meters<rules.meters)return fail('Explore '+rules.meters+' m to log a dive.');
  if(!Number.isSafeInteger(style.dives+1))return fail('Your dive log is full.');
  style.dives++;
 }else if(m.operation==='equip'){
  if(p.zone!=='dive_shop'||now-p.updated>2500)return fail('Visit the Dive Master first.');
  if(!allowed(m.look,style.dives))return fail('Finish more dives to unlock that look.');
  style.look=m.look;
 }else return fail('Choose a dive locker option.');
 return saveStyle(store,profile,style,logging?p.diveTrip:null);
}

function saveStyle(store,profile,style,trip){
 const old=profile.diveStyle;
 profile.diveStyle=style;
 try{store.save();}
 catch{
  let saved;
  try{saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];}catch{}
  if(saved?.id!==profile.id||saved?.diveStyle?.dives!==style.dives||saved.diveStyle.look!==style.look){
   if(old===undefined)delete profile.diveStyle;else profile.diveStyle=old;
   return {ok:false,text:'Could not save your dive. Try again.'};
  }
 }
 if(trip)trip.logged=true;
 return {ok:true,text:trip?'Dive logged.':'Look equipped.'};
}
