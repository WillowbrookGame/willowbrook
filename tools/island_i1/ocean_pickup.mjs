// O5. Coordinates for rescue navigation and charter checks are Town metres.
// Tickets and boat seats stay in this process. Only a dry port is saved.
import {forgetSeat,available,reefPoint} from './ocean_entry.mjs';

const gap=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
const bearing=(a,b)=>Math.atan2(b.x-a.x,b.z-a.z);
const point=(a,x,z)=>({x:a.x+x,z:a.z+z});
const still=b=>!b.lease&&!b.pending&&!b.sim.assist&&!b.sim.ashore&&Math.abs(b.sim.boat.speed)<.65;
const labels={home:'Beach pier',snow:'Snowbell',reef:'Reef Platform',lantern:'Lantern Key'};

export class OceanPickup {
  constructor(w,active,chart=null){
    this.chart=chart;
    this.w=w;
    this.active=active;
    this.deck=w.sea.ports.get('reef');
    this.ladder=point(this.deck,0,29);
    this.serial=0;
    this.reservations=new Set();
  }
  swimmer(q,p){
    if(q.diving){
      if(!p||p.zone!=='reef'||Date.now()-p.updated>2500||p.y< -1.45||
          ![p.x,p.y,p.z].every(Number.isFinite))return null;
      const [x,z,angle]=this.w.sea.chart.reef, a=angle*Math.PI/180;
      return {x:x+p.x*Math.cos(a)-p.z*Math.sin(a),z:z+p.x*Math.sin(a)+p.z*Math.cos(a)};
    }
    return q.rest?.kind==='swim'&&!q.rest.ride ? point(this.deck,q.rest.x,q.rest.z):null;
  }
  nearest(pos){
    return Object.keys(this.w.ports).filter(k=>labels[k]).sort((a,b)=>
      gap(this.w.ports[a],pos)-gap(this.w.ports[b],pos))[0];
  }
  start(q){
    q.lastDry=q.port;
    q.ticket=++this.serial;
    q.pickup=null;
    q.departed=false;
    q.warnUntil=0;
  }
  finish(q){
    forgetSeat(this.w,q);
    if(q.boat&&q.lastDry)q.port=q.lastDry;
    q.lastDry=null;
    q.pickup=null;
    q.invited=null;
    q.ticket=0;
  }
  land(q,port){
    this.finish(q);
    q.port=port;
    q.field=false;
    q.rest=null;
    q.ready=null;
    q.foot=this.w.spawn(q);
    if(port==='reef')Object.assign(q.foot,{x:q.id%2?.64:-.64,z:27,yaw:Math.PI});
    q.moved=this.w.tick;
  }
  disconnect(q,p){
    if(!q.ticket)return;
    const pos=this.swimmer(q,p);
    const anchor=q.anchor;
    // Only a stopped, nearby, original crew boat is eligible for a short
    // reconnect. Never acquire a new boat by signing out in open water.
    if(pos&&available(this.w,q)&&gap(pos,anchor.sim.boat)<=5){
      q.returnSeat={pos,until:this.w.tick+900};
      this.reservations.add(q);
    }else forgetSeat(this.w,q);
    q.port=q.lastDry;
    q.lastDry=null;
    q.ticket=0;
    q.pickup=null;
    q.invited=null;
    q.rest=null;
    q.foot=this.w.spawn(q);
  }
  clearSeat(q){
    this.reservations.delete(q);
    q.returnSeat=null;
    forgetSeat(this.w,q);
  }
  reconnect(q){
    if(!q.returnSeat)return;
    const b=q.anchor;
    if(q.returnSeat.until>this.w.tick&&available(this.w,q)&&gap(q.returnSeat.pos,b.sim.boat)<=5){
      if(!b.captain)b.captain=q;
      else b.rider=q;
      q.boat=b;
    }
    this.clearSeat(q);
  }
  expire(){
    for(const q of this.reservations){
      if(q.returnSeat.until<=this.w.tick||!available(this.w,q)||gap(q.returnSeat.pos,q.anchor.sim.boat)>5)
        this.clearSeat(q);
    }
  }
  // Invitations bind a single nearby swimmer, the captain and this boat.
  canInvite(b){
    return b&&this.w.boats.has(b)&&b.captain?.online&&!b.rider&&!b.swimmers?.size&&still(b);
  }
  candidate(b){
    if(!this.canInvite(b))return null;
    let best=null,range=6;
    for(const [p,q] of this.active){
      const pos=this.swimmer(q,p);
      if(!pos||!q.online||q.boat||!q.ticket)continue;
      const d=gap(pos,b.sim.boat);
      if(d<range){range=d;best=q;}
    }
    return best;
  }
  invite(q,m){
    const b=q.boat;
    if(!b||b.id!==m.boat||b.captain!==q)return;
    const other=this.candidate(b);
    if(other&&other.id===m.guest){
      other.invited={boat:b,captain:q,until:this.w.tick+600,id:++this.serial};
      this.w.message(q,'Invitation sent. Keep the boat still.');
    }
  }
  validInvite(q,pos){
    const offer=q.invited;
    if(!offer)return false;
    if(!pos||offer.until<=this.w.tick||offer.boat.captain!==offer.captain||
        !this.canInvite(offer.boat)||gap(pos,offer.boat.sim.boat)>6){
      q.invited=null;
      return false;
    }
    return true;
  }
  // Reef pickups use a small tender at the south side, separate from
  // the charter berth. Never reserve, steal or obstruct a fleet lease.
  landing(port,pos){
    if(port==='reef')return point(this.deck,pos.x<this.deck.x?-5:5,33);
    if(this.chart){
      const d=this.chart.point(port);
      if(port==='home')return point(d,0,4);
      if(port==='lantern')return point(d,0,-4);
      if(port==='snow')return point(d,3,-4);
    }
    return this.w.ports[port];
  }
  safe(p,q){
    const {w}=this;
    if(this.chart&&!this.chart.water(p.x,p.z))return false;
    if(!Number.isFinite(p.x)||!Number.isFinite(p.z)||w.sea.edge({...p,speed:0}).gap<0)return false;
    if(gap(p,this.deck)<60){
      if(gap(p,point(this.deck,0,21))<10.1||
          (Math.abs(p.x-this.deck.x)<4.6&&p.z>this.deck.z+3&&p.z<this.deck.z+21))return false;
    }else if(w.sea.blocked({...p,yaw:0}))return false;
    for(const b of w.boats)if(gap(p,b.sim.boat)<5.7)return false;
    for(const other of this.active.values()){
      const boat=other.pickup?.boat;
      if(other!==q&&boat&&gap(p,boat)<4.4)return false;
    }
    return true;
  }
  clear(a,b,q){
    const n=Math.ceil(gap(a,b));
    if(!n||n>350)return false;
    for(let j=0;j<=n;j++){
      if(!this.safe(point(a,(b.x-a.x)*j/n,(b.z-a.z)*j/n),q))return false;
    }
    return true;
  }
  dispatch(q,pos,port){
    let dock=this.landing(port,pos);
    // In open water the tender approaches from outside the immediate
    // camera area. Return to the named port along a clear leg or offer
    // the existing explicit fallback if the coast blocks the trip.
    if(this.chart&&gap(pos,dock)>30){
      const a=bearing(pos,dock);
      const near=point(pos,Math.sin(a)*18,Math.cos(a)*18);
      if(!this.clear(near,dock,q))return {phase:'blocked',port};
      dock=near;
    }
    // Pick an approach that leaves a short swim alongside the hull.
    // Never path through the platform to reach someone on its far side.
    const side=pos.x<this.deck.x?-1:1;
    const corners=[point(this.deck,side*13,33),point(this.deck,side*13,10)];
    const outer=[point(this.deck,side*12,46),point(this.deck,side*6,48)];
    const routes=port==='reef'?[[],corners.slice(0,1),corners,outer.slice(0,1),outer]:[[]];
    const angle=bearing(pos,dock);
    for(const turn of [0,1,-1,2,-2,3,-3,4]){
      const a=angle+turn*Math.PI/4;
      const target=point(pos,Math.sin(a)*3.1,Math.cos(a)*3.1);
      if(!this.safe(target,q))continue;
      const starts=[dock];
      if(port==='reef')starts.push(point(this.deck,side*10,34));
      for(const start of starts){
        if(gap(start,pos)<6||!this.safe(start,q))continue;
        for(const via of routes){
          const path=[start,...via,target];
          if(!path.slice(1).every((b,i)=>this.clear(path[i],b,q)))continue;
          return {port,phase:'coming',boat:{...start,yaw:bearing(start,path[1])},path,index:1,
            target,until:this.w.tick+3600,last:this.w.tick};
        }
      }
    }
    return {phase:'blocked',port};
  }
  command(q,p,m){
    const pos=this.swimmer(q,p);
    if(!q.ticket||m.ticket!==q.ticket||q.rest?.ride)return;
    if(m.action==='cancel'){
      q.pickup=null;
      q.ticket=++this.serial;
    }else if(m.action==='call'&&pos&&!q.pickup&&m.dock===this.nearest(pos)){
      q.pickup=this.dispatch(q,pos,m.dock);
      q.ticket=++this.serial;
    }
  }
  // Commit only after the swimmer explicitly accepts the current offer.
  board(q,p,m){
    const pos=this.swimmer(q,p);
    if(!pos||!q.ticket||m.ticket!==q.ticket)return false;
    if(m.action==='land'&&this.chart){
      const dest=this.chart.exit(pos);
      if(!dest||dest.port!==m.dock)return false;
      this.chart.landing(q,dest,this);
      return true;
    }
    if(m.action==='join'&&this.validInvite(q,pos)&&m.invite===q.invited.id){
      const b=q.invited.boat;
      q.boat=b;
      this.finish(q);
      b.rider=q;
      q.rest=null;
      return true;
    }
    const r=q.pickup;
    if(!r||m.dock!==r.port)return false;
    if(m.action==='recover'&&['blocked','missed'].includes(r.phase)){
      this.land(q,r.port);
      return true;
    }
    if(m.action!=='board'||r.phase!=='waiting'||gap(r.boat,pos)>4.8||!this.safe(r.boat,q))return false;
    forgetSeat(this.w,q);
    q.invited=null;
    q.ticket=++this.serial;
    r.phase='riding';
    if(this.chart){
      const end=this.landing(r.port,pos);
      if(gap(end,r.path[0])>18)r.path.unshift(end);
    }
    r.index=r.path.length-2;
    r.last=this.w.tick;
    this.seat(q,r);
    return true;
  }
  seat(q,r){
    q.rest={kind:'swim',ride:true,x:r.boat.x-this.deck.x,z:r.boat.z-this.deck.z,yaw:r.boat.yaw,tick:this.w.tick};
  }
  advance(q,p){
    const r=q.pickup;
    if(!r?.boat)return;
    const tick=this.w.tick,pos=this.swimmer(q,p);
    if(r.phase!=='riding'&&(tick>=r.until||!pos||gap(pos,r.target)>10)){
      q.pickup={phase:'missed',port:r.port};
      return;
    }
    if(r.phase==='waiting'&&this.safe(r.boat,q))return;
    const end=r.path[r.index];
    const dist=gap(r.boat,end), travel=Math.min(dist,(tick-r.last)*(r.phase==="riding"&&dist>12?.21:.078));
    r.last=tick;
    const yaw=bearing(r.boat,end);
    const next=point(r.boat,Math.sin(yaw)*travel,Math.cos(yaw)*travel);
    if(!this.safe(next,q)){
      if(r.phase==='riding')this.land(q,r.port);
      else q.pickup={phase:'blocked',port:r.port};
      return;
    }
    Object.assign(r.boat,next,{yaw});
    if(r.phase==='riding')this.seat(q,r);
    if(travel<dist)return;
    if(r.phase==='riding'){
      if(--r.index<0)this.land(q,r.port);
    }else if(++r.index===r.path.length){
      r.phase='waiting';
      r.index--;
      r.until=tick+1200;
    }
  }
  view(q,p){
    const pos=this.swimmer(q,p);
    if(!pos&&!q.rest?.ride)return null;
    const r=q.pickup;
    const dock=r?.port??this.nearest(pos);
    const info={ticket:q.ticket,dock,name:labels[dock],phase:r?.phase??'idle'};
    if(r?.boat){
      const b=r.boat;
      info.boat=q.diving?{...reefPoint(this.w.sea,b.x-this.deck.x,b.z-this.deck.z),
        yaw:b.yaw+this.w.sea.chart.reef[2]*Math.PI/180}:b;
      if(pos)info.distance=Math.round(gap(pos,b));
      info.ready=r.phase==='waiting'&&gap(pos,b)<=4.8;
    }
    if(pos){
      if(q.diving && available(this.w,q) && gap(pos,q.anchor.sim.boat)<5)info.reboard=true;
      info.ladder=Math.round(gap(pos,this.ladder));
      if(this.chart){
        info.exit=this.chart.exit(pos);
        info.edge=this.chart.water(pos.x,pos.z)===2;
        info.shore=Math.round(gap(pos,this.chart.point(dock)));
      }
      if(this.validInvite(q,pos))info.invite=q.invited.id;
    }
    return info;
  }
  warn(q){
    if(q.anchor&&!q.departed&&(!this.w.boats.has(q.anchor)||!still(q.anchor))){
      q.departed=true;
      q.warnUntil=this.w.tick+420;
    }
    return q.warnUntil>this.w.tick;
  }
}
