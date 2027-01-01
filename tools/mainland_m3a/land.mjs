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

export function mainland(dir){
  const {at,info}=survey(dir);
  if(!info.districts)throw Error('Expected the district survey');
  return {
    accepts(m){
      if(m.zone!=='town'||m.mainland!==true||m.skate||m.dive||m.vehicleSeat||m.rest)return false;
      const p=at(m.x,m.z);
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
      if(q.zone!==p.zone&&!(connected(q)&&connected(p))){
        for(const key of ['woodsPaddle','vehicleSeat','dive','jetpack','glide','skate'])delete row[key];
        row.rest='';
      }
      return row;
    }
  };
}
