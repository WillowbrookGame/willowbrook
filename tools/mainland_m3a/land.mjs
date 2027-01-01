// Optional host adapter. All interactions still use original local positions.
import {survey} from '../mainland_m2/survey.mjs';
import {worldPoint,connected,roadCount} from '../../game/network/browser/cedar_lane.mjs';
const angle=t=>Math.atan2(Math.sin(t),Math.cos(t));
export function world(p) {
  const {x,y,z,yaw}=p;
  switch(p.zone){
    case 'town': return {x,y,z,yaw};
    case 'neighborhood': return connected(p)?worldPoint(p,{x,y,z,yaw}):null;
    case 'woods': return p.riverValley?{x:174.7-z,y,z:x-12,yaw:angle(yaw-Math.PI/2)}:null;
    case 'airfield': return {x:x-26.8,y:y+.008,z:z-132,yaw};
    case 'skyhill': return {x:x+354,y,z:z+35,yaw};
    default: return null;
  }
}

export function mainland(dir,{park=false}={}){
  const {at,info}=survey(dir);
  if(!info.districts)throw Error('Expected the district survey');
  // Older trials have no firm trail index. Match the client fallback.
  park=park&&!!info.park_origin&&Number.isInteger(info.trail_start)&&info.trail_end>info.trail_start;
  // Cosmetic presence only. Bound the exception to the surveyed courts,
  // never accept a negative dry pose elsewhere or a swim inside the bowl.
  function court(m){
    if(!park||!info.park_origin)return false;
    const x=m.x-info.park_origin[0],z=m.z-info.park_origin[1];
    if(x< -59.5||x>65||Math.abs(z)>(x< -35?26:27))return false;
    const pool=x>=34&&x<=55.5&&Math.abs(z)<=14;
    const ramp=Math.abs(x-19)<=4.5&&z>=-19&&z<=3||
      Math.abs(x+19)<=5.5&&z>=-10&&z<=2;
    return m.y>=(pool?-3.95:-.32)&&(!m.grounded||m.y<=(ramp?3.95:2.6));
  }
  const shelf=Number.isInteger(info.shelf_start);
  const jetty=(x,z)=>z>54&&z<67&&x> -10.6&&x<4;
  function coastalPose(m){
    if(!shelf||!Number.isFinite(m.coastDepth)||m.coastDepth<0||m.grounded!==false||
       m.glide||m.jetpack||m.seaScooter||jetty(m.x,m.z))return false;
    const bed=at(m.x,m.z);
    if(!bed?.shelf||bed.depth<.84||bed.depth>5.9||m.coastDepth>Math.max(0,bed.depth-.92))return false;
    // The network pose is the body origin. Its draft changes during a stroke.
    const draft=info.water_y-m.y-m.coastDepth;
    return m.y>=bed.y-.04&&draft>=.24&&draft<=1.24;
  }
  // Only reconnects with the same authenticated session can continue a
  // coastal swim. Keep the last host-confirmed position briefly in memory.
  const paused=new Map();
  return {
    shelf,park,
    pause(p){
      if(!shelf||p.coastDepth==null||!p.session||!p.profile)return;
      const {x,y,z,coastDepth,updated,lastBank,coastTrip,session}=p;
      const id=p.profile.id;
      const anchor={x,y,z,coastDepth,updated,lastBank,coastTrip,session};
      paused.set(id,anchor);
      setTimeout(()=>{if(paused.get(id)===anchor)paused.delete(id);},30000).unref();
    },
    resume(p,session){
      const anchor=paused.get(p.profile.id);
      paused.delete(p.profile.id);
      if(anchor&&anchor.session===session)p.coastResume=anchor;
    },
    transition(p,m,now){
      const wet=m.coastDepth!==undefined;
      if(!wet&&p.coastDepth==null)return true;
      if(!shelf||m.zone!=='town'||!m.mainland||p.zone!=='town'||!p.mainland)return false;
      if(wet&&(!coastalPose(m)||(m.coastDepth>0&&!(p.profile.diveIntroduction&&p.profile.platformGear))))return false;
      const dist=Math.hypot(p.x-m.x,p.z-m.z);
      const dt=Math.min(2,(now-p.updated)/1000);
      if(!wet){
        const land=at(m.x,m.z);
        if(jetty(m.x,m.z)||!land||land.depth>1.12||Math.abs(land.y-m.y)>.4)return false;
        // A rescue can only return to the verified bank of this swim.
        if(p.lastBank&&Math.hypot(p.lastBank.x-m.x,p.lastBank.z-m.z)<2.5)return true;
      }
      if(dist>2+dt*8)return false;
      for(let i=1;i<dist;i++){
        const q=at(p.x+(m.x-p.x)*i/dist,p.z+(m.z-p.z)*i/dist);
        if(!q||!q.shelf&&wet&&p.coastDepth!=null||q.depth>5.9||jetty(p.x+(m.x-p.x)*i/dist,p.z+(m.z-p.z)*i/dist))return false;
      }
      return true;
    },
    bank(m){
      if(!shelf||m.zone!=='town'||!m.grounded||m.y<-.55||m.y>.4||jetty(m.x,m.z))return false;
      const ground=at(m.x,m.z);
      return ground&&ground.depth<.32&&Math.abs(ground.y-m.y)<.3;
    },
    accepts(m){
      if(m.zone!=='town'||m.mainland!==true||m.dive||m.vehicleSeat||m.rest)return false;
      if(m.coastDepth!==undefined)return !m.skate&&coastalPose(m);
      if(court(m))return true;
      if(m.skate&&!park)return false;
      const p=at(m.x,m.z);
      if(p?.shelf&&p.depth<=1.28&&!jetty(m.x,m.z))return m.y>=p.y-.32&&(!m.grounded||m.y<=p.y+.65);
      if(!p || p.depth>.04 || m.y<p.y-.32)return false;
      return !m.grounded || m.y<=p.y+.65;
    },
    focus(q,homes){
      if(q.zone!=='town'||Math.abs(q.z+12)>190)return 0;
      return Math.max(0,Math.min(roadCount(homes)-1,Math.floor((-79.2-q.x)/134)));
    },
    // Only project a nearby public avatar into its viewer's current frame.
    nearby(q,p,publicRow){
      const eye=world(q), point=world(p);
      if(!eye||!point||Math.hypot(point.x-eye.x,point.y-eye.y,point.z-eye.z)>62)return null;
      let {x,y,z,yaw}=point;
      if(q.zone==='woods'){[x,z]=[z+12,174.7-x];yaw=angle(yaw+Math.PI/2);}
      if(q.zone==='airfield'){x+=26.8;y-=.008;z+=132;}
      if(q.zone==='skyhill'){x-=354;z-=35;}
      if(q.zone!=='town'&&q.zone!=='skyhill'&&y>25)return null;
      const row={...publicRow,zone:q.zone,x,y,z,yaw,mainland:true};
      // The rider offset is relative, but a loose board stays in world
      // metres even while the owner's street address changes.
      if(park&&p.mainland&&p.skate&&!p.vehicleSeat&&!p.jetpack&&!p.glide&&!p.dive&&
         ['town','neighborhood'].includes(p.zone)&&['town','neighborhood'].includes(q.zone)){
        const [bx,by,bz]=p.skate.at;
        if(p.skate.mode==='riding'||Math.hypot(bx-x,by-y,bz-z)<=32)row.skate=p.skate;
      }
      if(p.coastDepth!=null)row.coastDepth=p.coastDepth;
      if(q.zone!==p.zone&&!(connected(q)&&connected(p))){
        for(const key of ['woodsPaddle','vehicleSeat','dive','jetpack','glide','skate'])delete row[key];
        row.rest='';
      }
      return row;
    }
  };
}
