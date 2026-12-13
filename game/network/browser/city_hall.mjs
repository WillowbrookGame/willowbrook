import {readFileSync} from 'node:fs';
export const CITY_HALL=JSON.parse(readFileSync(new URL('./city_hall_route.json',import.meta.url),'utf8'));
const zone='city_hall';
const ready=(p,now)=>p?.grounded===true&&Number.isFinite(p.y)&&Math.abs(p.y)<1.25&&Number.isFinite(p.updated)&&p.updated>0&&now-p.updated>=0&&now-p.updated<=1800;
const near=(p,point,radius)=>Number.isFinite(p.x)&&Number.isFinite(p.z)&&Math.hypot(p.x-point[0],p.z-point[1])<=radius;
const validLease=p=>p?.profile?.id!=null&&p.hallLease?.owner===p.profile.id;

// The lease is private to one admitted peer. It is not a save or a client claim.
export function cityHallCommand(p,m,now){
 if(Object.keys(m).some(k=>!['type','action','operation'].includes(k)))return {error:'Use the City Hall front door.'};
 if(m.operation==='leave'){p.hallLease=null;return {text:'Left City Hall.'};}
 if(m.operation!=='enter'||p.zone!=='town'||!ready(p,now)||p.carId!=null||p.vehicleSeat!=null||p.petHome?.inRoom
   ||!near(p,CITY_HALL.door,CITY_HALL.entryRadius)||p.z<CITY_HALL.door[1]-.12)
  return {error:'Walk to the City Hall front door first.'};
 p.hallLease={owner:p.profile.id,expires:now+10000,entered:false};
 return {text:'City Hall is open.'};
}

export function cityHallPoseAllowed(p,pose,now,requireLease=true){
 if(pose.zone!==zone){
  // The browser emits a private placeholder while changing scenes. Ignore
  // it only during a valid, short-lived doorway handoff; first arrival must
  // still be at the lobby spawn, and exiting an entered hall revokes access.
  if(pose.zone==='private'&&p.zone==='town'&&validLease(p)&&!p.hallLease.entered&&
    now<=p.hallLease.expires&&near(p,CITY_HALL.door,CITY_HALL.entryRadius+1))return false;
  if(p.hallLease&&(p.hallLease.entered||pose.zone!=='town'||now>p.hallLease.expires||
    !near(pose,CITY_HALL.door,CITY_HALL.entryRadius+1)))p.hallLease=null;
  return true;
 }
 if(!near(pose,[0,0],12)||Math.abs(pose.x)>CITY_HALL.roomBounds[0]+.3||Math.abs(pose.z)>CITY_HALL.roomBounds[1]+.3||pose.y<-.2||pose.y>5)return false;
 // Invite-only games share positions but have no account door or Mayor commands.
 if(!requireLease)return true;
 if(!validLease(p))return false;
 if(p.hallLease.entered)return p.zone===zone;
 if(now>p.hallLease.expires||p.zone!=='town'||!near(pose,CITY_HALL.spawn,2.2))return false;
 p.hallLease.entered=true;
 return true;
}

export function atCityHallCounter(p,now){
 return p?.zone===zone&&validLease(p)&&p.hallLease.entered&&ready(p,now)&&p.vehicleSeat==null&&p.carId==null&&
  p.z>=CITY_HALL.counterFront&&near(p,CITY_HALL.counter,CITY_HALL.counterRadius);
}
