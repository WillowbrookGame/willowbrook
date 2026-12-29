// One aircraft shares the same server profiles, ports and clock as the charters.
import {Fleet} from './voyage_fleet.mjs';
import {Bay,field} from './voyage_bay.mjs';
const clamp=t=>Math.max(0,Math.min(1,t));
const smooth=t=>clamp(t)**2*(3-2*clamp(t));
const angle=t=>Math.atan2(Math.sin(t),Math.cos(t));
const deck=4.34;
const apron=id=>({x:4+(id%2)*1.5,y:0,z:5,yaw:Math.PI});
const north={x:field.x,z:field.z-110};

export class Crossing extends Fleet {
  constructor(sea){
    super(sea);
    this.air=new Bay(sea);
    this.flight=0;
    this.guided=false;
    this.reserved=null;
  }
  join(key){
    const known=this.players.has(key);
    const p=super.join(key);
    if(!p)return null;
    if(!known){
      p.profile.airMail=p.id===1?3:0;
      p.field=true;
    }
    if(p.port==='snow' && p.field)p.foot=apron(p.id);
    p.safe=0;
    return p;
  }
  seat(p){return p===this.air.pilot||p===this.air.rider}
  atGate(p){
    return p.port==='home'?p.field:p.port==='snow' && Math.hypot(p.foot.x-5,p.foot.z-6)<5;
  }
  releaseAir(dest){
    for(const p of [this.air.pilot,this.air.rider]){
      if(!p)continue;
      if(dest && p.online && dest!==p.port){p.port=dest;p.visits++}
      p.field=true;
      if(p.port==='snow')p.foot=apron(p.id);
      p.moved=this.tick;
      p.safe=0;
    }
    this.air.reset();
    this.guided=false;
    this.reserved=null;
  }
  leave(p){
    super.leave(p);
    p.safe=0;
    if(p===this.air.pilot)this.releaseAir(null);
  }
  board(p,m){
    if(p.port==='home' && p.field)return;
    super.board(p,m);
    if(p.boat)p.field=false;
  }
  clear(port){
    return [this.air.pilot,this.air.rider].every(p=>!p||(p.online && p.safe>this.tick && p.runway===port));
  }
  aligned(){
    const a=this.air,b=a.plane,q=this.pier.local(b);
    if(a.phase!=='fly')return null;
    if(q.z>=-380 && q.z<=-265 && Math.abs(q.x)<46 &&
        Math.cos(b.yaw-this.pier.yaw)<-.89 && b.y>=68 && b.y<=116)return 'snow';
    if(Math.abs(b.x-field.x)<14 && b.z>=field.z-125 && b.z<=field.z-64 &&
        Math.cos(b.yaw)<-.89 && b.y<=48)return 'home';
    return null;
  }
  canLand(){
    const port=this.aligned();
    return port && !this.reserved && this.clear(port)?port:null;
  }
  final(){
    const dest=this.canLand();
    if(!dest)return;
    const a=this.air,b=a.plane;
    this.reserved=dest;
    a.began=this.tick;
    a.entry={...b,...(dest==='snow'?this.pier.local(b):{})};
    a.phase=dest==='snow'?'descent':'final';
  }
  launch(){
    const a=this.air;
    if(a.phase!=='parked'||!this.clear(this.from))return;
    a.invite=false;
    a.phase=this.from==='snow'?'climb':'roll';
    a.began=this.tick;
    this.leg=0;
  }
  command(p,m){
    if(!p.online||!m)return;
    const a=this.air;
    if(p.boat)return super.command(p,m);
    if(m.op==='strip'){
      p.runway=m.port;
      p.safe=this.tick+60;
      return;
    }
    if(!this.seat(p)){
      if(m.op==='transfer' && p.port==='home' && !this.pier.fishing.visual(p).cast){
        p.field=!p.field;
        return;
      }
      if(m.op==='fly' || m.op==='guideRide' || m.op==='airRide'){
        if(!this.atGate(p)||p.runway!==p.port||p.safe<=this.tick)return;
        if(m.op==='airRide'){
          if(a.invite && this.from===p.port && m.flight===this.flight && !a.rider){
            a.rider=p;a.invite=false;
          }
          return;
        }
        if(a.pilot || (m.op==='fly' && p.profile.airMail!==3))return;
        this.flight++;
        this.from=p.port;
        this.guided=m.op==='guideRide';
        this.expires=this.tick+1500;
        a.pilot=p;
        if(p.port==='snow')Object.assign(a.plane,this.pier.world(0,4),{y:deck+.04,yaw:this.pier.yaw});
        if(this.guided)this.launch();
        return;
      }
      if(p.field && p.port==='home' && m.op==='cast')return;
      return super.command(p,m);
    }
    if(m.flight!==this.flight)return;
    if(m.op==='rescue'){
      if(p===a.pilot)this.releaseAir(null);
      else a.rider=null;
      return;
    }
    if(p!==a.pilot || this.guided)return;
    if(m.op==='launch')this.launch();
    if(m.op==='touchdown')this.final();
    if(m.op==='invite' || (m.op==='input' && a.phase==='fly'))a.command(p,m);
  }
  route(){
    return this.from==='snow'?
      [{x:field.x-110,z:field.z-94},{x:field.x,z:field.z-150},field]:
      [{x:-106,z:-204},this.pier.world(0,-455),this.pier.origin];
  }
  guide(){
    const a=this.air,b=a.plane,path=this.route();
    let pt=path[this.leg];
    if(this.leg<path.length-1 && Math.hypot(b.x-pt.x,b.z-pt.z)<19)pt=path[++this.leg];
    if(this.leg===path.length-1 && this.aligned()){
      if(this.canLand())this.final();
      return;
    }
    // Retry a missed pass from a fresh intercept. Never capture the wrong runway.
    if(this.leg===path.length-1 && Math.hypot(b.x-pt.x,b.z-pt.z)<54)this.leg=0;
    const error=angle(Math.atan2(b.x-pt.x,b.z-pt.z)-b.yaw);
    a.command(a.pilot,{op:'input',turn:error*2.8,climb:0,boost:true});
  }
  advance(){
    super.advance();
    const a=this.air,b=a.plane;
    a.tick=this.tick-1;
    if(!a.pilot)return;
    if(a.rider && !a.rider.online && a.rider.expires<=this.tick)a.rider=null;
    if(a.phase==='parked' && this.tick>=this.expires)return this.releaseAir(null);
    if(this.guided && a.phase==='fly')this.guide();
    if(this.reserved && !this.clear(this.reserved)){
      // Abort before descending further. On the snow side keep the protected
      // centerline until back above the mountains.
      if(a.phase==='descent'){
        a.phase='escape';a.began=this.tick;
        a.escape={...b,...this.pier.local(b)};
      }else {a.phase='fly';a.level=36}
      this.reserved=null;
      this.leg=0;
    }
    const seconds=(this.tick-a.began)/60;
    if(a.phase==='descent'){
      const e=a.entry, length=5-e.z;
      const d=seconds*20, brake=clamp((d-length+30)/60);
      const z=Math.min(5,e.z+d-30*brake**2);
      const blend=smooth(d/92);
      // Keep the approach above the bridge and the village light strings.
      // Join a common glide slope before the final 140 m, then flare.
      const remaining=Math.max(0,-z);
      const slope=remaining<12?remaining**2/24:remaining-6;
      const h=slope*.39+(e.y-deck-.04-(-e.z-6)*.39)*smooth((remaining-140)/(-e.z-140));
      Object.assign(b,this.pier.world(e.x*(1-blend),z),{
        y:deck+.04+h,yaw:e.yaw+angle(this.pier.yaw+Math.PI-e.yaw)*blend,
        pitch:-.29*smooth(h/5)*smooth(d/24),bank:e.bank*(1-blend),speed:20*(1-brake)});
      if(brake===1)this.releaseAir('snow');
      return;
    }
    if(a.phase==='climb'||a.phase==='escape'){
      const out=a.phase==='climb', start=out?{x:0,z:4,y:deck+.04}:a.escape;
      const d=out?(seconds<3?3*seconds**2:18*seconds-27):seconds*15;
      // A late wave-off must still pass under the chairlift. Follow the
      // verified line to the far side of its cables before pitching up.
      const under=!out && start.z>=-140?Math.max(0,-32-start.z):0;
      const h=out?Math.max(0,d-12)*.405:-.39*Math.min(under,d)+Math.max(0,d-under)*10/15;
      const blend=smooth(d/48);
      Object.assign(b,this.pier.world(start.x*(1-blend),start.z+(out?-d:d)),{
        yaw:this.pier.yaw+(out?0:Math.PI),y:Math.min(Math.max(98,start.y),start.y+h),
        pitch:d<under?-.29:.32*smooth((h+under*.39)/6)*(1-smooth((start.y+h-88)/10)),bank:0,speed:out?Math.min(18,seconds*6):15});
      if(b.y>=98){a.phase='fly';a.level=36}
      return;
    }
    const landing=a.phase==='final';
    const crew=[a.pilot,a.rider];
    a.advance();
    if(landing && !a.pilot){
      [a.pilot,a.rider]=crew;
      this.releaseAir('home');
    }
  }
  view(p){
    const state=super.view(p),a=this.air,seat=this.seat(p);
    const air=a.view(p);
    air.flight=this.flight;
    air.guided=this.guided;
    air.clear=!!a.pilot&&this.clear(this.from);
    air.invite=air.invite && p.port===this.from;
    air.land=this.canLand();
    air.aligned=this.aligned();
    air.gate=this.atGate(p);
    air.aim=this.from==='snow'?north:this.pier.world(0,-355);
    state.air=air;
    state.field=p.field;
    state.ashore=state.ashore&&!seat;
    state.riders=state.riders.filter(r=>![a.pilot?.id,a.rider?.id].includes(r.id));
    if(p.field && p.port==='snow')state.spawn=apron(p.id).x;
    return state;
  }
}
