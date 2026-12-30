// O4 is a bounded trial in metres from the Reef pier. All launch positions
// come from the host simulation. A client can request a side, never a pose.
export function swimWater(x,z){
  return x>=-16 && x<=84 && z>=4 && z<=50 &&
    Math.hypot(x,z-21)>=8.25 && !(Math.abs(x)<2.72 && z<21);
}

export function reefPoint(sea,x,z){
  const d=sea.ports.get('reef'), [ox,oz,deg]=sea.chart.reef;
  const a=deg*Math.PI/180,c=Math.cos(a),s=Math.sin(a);
  const dx=d.x+x-ox,dz=d.z+z-oz;
  return {x:c*dx+s*dz,z:c*dz-s*dx};
}

export function exitSide(w,q,moving,chart=null){
  const b=q.boat;
  if(!b || b.lease || b.pending || b.sim.assist || b.sim.ashore)return null;
  const d=w.sea.ports.get('reef'), {x,z,yaw,speed}=b.sim.boat;
  if(!moving && Math.abs(speed)>.1)return null;
  // Stay in the surveyed open water south of the ladder, within swimming
  // distance of a known exit. Check the full outward step and forward drift.
  const trial=Math.hypot(x-d.x,z-d.z-39)<=13;
  if(!trial&&(!chart||Math.abs(speed)>.1))return null;
  if(chart&&!chart.water(x,z))return null;
  const input=b.sim.input;
  const turn=input && b.sim.tick-input.tick<=18 ? input.steer*(1.55-.035*Math.abs(speed)):0;
  for(const side of b.captain===q?[-1,1]:[1,-1]){
    let point;
    for(let i=0;i<=8;i++){
      const t=i/8, width=side*(2.2+1.4*t);
      const dt=t*.18, heading=yaw+turn*dt;
      const px=x-d.x+Math.cos(heading)*width+Math.sin(yaw+turn*dt*.5)*speed*dt;
      const pz=z-d.z-Math.sin(heading)*width+Math.cos(yaw+turn*dt*.5)*speed*dt;
      if(chart){
        const local=reefPoint(w.sea,px,pz);
        if(!chart.allowed(px,pz)||chart.floor(local.x,local.z)>-1.3||
            Math.hypot(px,pz-29)<2||[...w.boats].some(other=>other!==b&&
              Math.hypot(px+d.x-other.sim.boat.x,pz+d.z-other.sim.boat.z)<5)){
          point=null;break;
        }
      }else if(!swimWater(px,pz)||pz<30||pz>49||Math.hypot(px,pz-29)<2){point=null;break;}
      point={x:px,z:pz,yaw:Math.atan2(Math.sin(heading),Math.cos(heading)),speed,side};
    }
    if(point)return point;
  }
  return null;
}

export function pierExit(q,side){
  if(![-1,1].includes(side)||q.foot.x*side<1.45||q.foot.z<6.1||q.foot.z>11.6||
      (side>0&&Math.abs(q.foot.z-9)<.55))return null;
  return {x:side*3.15,z:q.foot.z,yaw:side*Math.PI/2,speed:0};
}

export function leaveSeat(w,q){
  const b=q.boat;
  if(!b)return;
  b.open=false;
  if(b.captain===q){
    w.stop(b);
    b.captain=null;
  }else b.rider=null;
  q.boat=null;
  q.ready=null;
  q.anchor=b;
  b.swimmers??=new Set();
  b.swimmers.add(q);
}
export function forgetSeat(w,q){
  const b=q.anchor;
  if(!b)return;
  b.swimmers.delete(q);
  q.anchor=null;
  if(!b.swimmers.size&&!b.rider&&!b.captain)w.boats.delete(b);
}
export function available(w,q){
  const b=q.anchor;
  return b && w.boats.has(b) && !b.lease && !b.pending && !b.sim.assist &&
    Math.abs(b.sim.boat.speed)<.65 && (!b.captain||!b.rider);
}
export function reboard(w,q,p){
  if(!available(w,q))return false;
  const b=q.anchor, d=w.sea.ports.get('reef');
  const x=b.sim.boat.x-d.x,z=b.sim.boat.z-d.z;
  const a=q.diving?reefPoint(w.sea,x,z):{x,z};
  const pos=q.diving?p:q.rest;
  if(!pos || (q.diving && (p.zone!=='reef'||p.y< -1.65||Date.now()-p.updated>2500)) ||
      Math.hypot(a.x-pos.x,a.z-pos.z)>5.45)return false;
  if(!b.captain)b.captain=q;
  else b.rider=q;
  q.boat=b;
  q.rest=null;
  forgetSeat(w,q);
  return true;
}
