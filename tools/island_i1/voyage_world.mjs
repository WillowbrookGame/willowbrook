import {readFileSync} from 'node:fs';
import {Harbor,dt,polygon} from './helm_world.mjs';
import {saveActivity} from '../../game/network/browser/activity_saves.mjs';

const approach=(a,b,max)=>a+Math.max(-max,Math.min(max,b-a));
const angle=x=>Math.atan2(Math.sin(x),Math.cos(x));
const copy=()=>({
  pets:{activeId:'p1',owned:[{id:'p1',species:'fox'}]},
  activitySaves:{snowbell:{kit:1,gas:false,level:1,fx_off:false,music_off:false,
    badges:3,records:[72.4,0,94.1,0],cups:2,medals:[1,1,0]}}
});

// The renderer and the host use the same concave shore, including the cut
// for the low quayside. All positions here are Snowbell-local metres.
const basin=JSON.parse(readFileSync(new URL('./voyage_basin.json',import.meta.url)));
const shore=polygon(basin.rim);
const [left,right,front,top]=basin.marina;
const [fx,fz,fw,fl]=basin.finger;
export function onSnow({x,y,z}) {
  if (x>=left && x<=right && z>=front && z<=top)
    return Math.abs(y+4.04*Math.min(1,(top-z)/16))<.65;
  if ((Math.abs(x-fx)<=fw/2 && Math.abs(z-fz)<=fl/2) ||
      (Math.abs(x+35)<=2 && z>=-134 && z<=front) ||
      (Math.abs(x+35)<=11 && z>=-138 && z<=-134)) return Math.abs(y+4.04)<.65;
  return Math.abs(y)<.65 && shore({x,z}).gap>=-.01;
}

export class Voyage extends Harbor {
  constructor(sea) {
    super({...sea,blocked:p=>{
      const q=this.local(p);
      if (Math.abs(q.x)<185 && Math.abs(q.z)<175 &&
          (shore(q).gap>=-5.5 || (q.x>left-6 && q.x<right+6 && q.z>front-6 && q.z<top))) return 'village';
      return sea.blocked(p);
    }});
    const [x,z,deg]=sea.chart.snow;
    this.origin={x,z};
    this.yaw=-deg*Math.PI/180;
    this.c=Math.cos(this.yaw);
    this.s=Math.sin(this.yaw);
    this.pier=this.world(-35,-145);
    this.writes=0;
  }
  world(x,z) {
    return {x:this.origin.x+x*this.c+z*this.s,z:this.origin.z+z*this.c-x*this.s};
  }
  local(p) {
    const x=p.x-this.origin.x,z=p.z-this.origin.z;
    return {x:x*this.c-z*this.s,z:z*this.c+x*this.s};
  }
  reset() {
    super.reset();
    this.ashore=false;
  }
  join() {
    const p=super.join();
    p.profile=copy();
    p.port='home';
    return p;
  }
  get dockPort() {
    for(const d of this.sea.ports?.values()??[]){
      const edge=d.mooring.z+1;
      if(Math.abs(this.boat.x-d.x)<=9 && this.boat.z>=d.z-19 && this.boat.z<=edge)return d.id;
    }
    return this.arrival?'snow':'home';
  }
  get arrival() {
    const {x,z}=this.local(this.boat);
    // Include the last fraction of a metre at the pier's collision face.
    // Allow a wide, clear approach across the mouth of the marina.
    return x>=-47 && x<=4 && z>=-174 && z<=-130;
  }
  get ready() {
    return super.ready || (!this.assist && this.dockPort!=='home' && Math.abs(this.boat.speed)<2);
  }
  command(p,m) {
    if (!this.guests.has(p) || !m) return;
    if (p===this.captain) {
      if (m.op==='tow') {
        if (p.port==='snow') return this.unload();
        return super.command(p,m);
      }
      if (this.ashore) {
        if (m.op==='board') {
          this.ashore=false;
          this.tell(p,'Reverse out, then turn toward open water.');
        } else if (m.op==='garage') {
          const result=saveActivity({save:()=>this.writes++},p.profile,{type:'progress',
            action:'activitySave',requestId:'voyage_001',section:'snowbell',operation:'update',value:m.value});
          if (!result.ok) this.tell(p,'Garage update declined.');
        }
        return;
      }
      if (m.op==='dock') {
        if (!this.ready || m.safe!==this.dockPort)
          return this.tell(p,'Wait for the landing or turn back.');
        if (this.dockPort!=='home') {
          this.input=null;
          this.boat.speed=0;
          this.assist=this.dockPort;
          return;
        }
      }
    }
    super.command(p,m);
  }
  unload(port='snow') {
    const {x,z,yaw}=this.sea.ports?.get(port)?.mooring??{...this.pier,yaw:this.yaw};
    this.boat={x,z,yaw,speed:0};
    this.assist=null;
    this.input=null;
    this.obstacle='';
    this.captain.port=port;
    this.ashore=true;
  }
  move() {
    if (!this.ashore) super.move();
  }
  dock() {
    const extra=this.sea.ports?.get(this.assist);
    if (!extra && this.assist!=='snow') {
      const p=this.captain;
      super.dock();
      if (!this.captain) p.port='home';
      return;
    }
    const b=this.boat;
    // The approach is in pier-local axes, including rotated Snowbell.
    // Align outside the end of the pier, then ease in parallel. A hull
    // already touching the pier must back clear before it can rotate.
    const pos=extra?b:this.local(b);
    const berth=extra?.mooring??{x:-35,z:-145,yaw:this.yaw};
    const turn=angle(berth.yaw-b.yaw);
    const clear=extra?extra.z-1:fz-fl/2-6;
    const aligned=Math.abs(pos.x-berth.x)<.001 && Math.abs(turn)<.001;
    let x=berth.x,z=berth.z,yaw=berth.yaw;
    if(!aligned){
      z=clear;
      if(pos.z>clear+.001){x=pos.x;yaw=b.yaw;}
    }
    const d=Math.hypot(x-pos.x,z-pos.z);
    const speed=Math.min(6,3.5+d*.18);
    const t=Math.min(1,dt*speed/Math.max(d,.001));
    x=pos.x+t*(x-pos.x);
    z=pos.z+t*(z-pos.z);
    const next={...(extra?{x,z}:this.world(x,z)),yaw:b.yaw+approach(0,angle(yaw-b.yaw),dt*1.5)};
    if (this.sea.blocked(next)) {
      this.assist=null;
      this.tell(this.captain,'Back into open water to realign.');
      return;
    }
    Object.assign(b,next);
    if (aligned && t===1) this.unload(this.assist);
  }
  view(p) {
    return {...super.view(p),ashore:p===this.captain && this.ashore,arrival:this.arrival,dockPort:this.dockPort,
      port:p.port,garage:p.profile.activitySaves.snowbell,pets:p.profile.pets,writes:this.writes};
  }
}
