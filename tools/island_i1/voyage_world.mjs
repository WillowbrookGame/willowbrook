import {Harbor,dt} from './helm_world.mjs';
import {saveActivity} from '../../game/network/browser/activity_saves.mjs';

const approach=(a,b,max)=>a+Math.max(-max,Math.min(max,b-a));
const angle=x=>Math.atan2(Math.sin(x),Math.cos(x));
const copy=()=>({
  pets:{activeId:'p1',owned:[{id:'p1',species:'fox'}]},
  activitySaves:{snowbell:{kit:1,gas:false,level:1,fx_off:false,music_off:false,
    badges:3,records:[72.4,0,94.1,0],cups:2,medals:[1,1,0]}}
});

// Preserve the I1 chart. Only add the new village bank inside the existing circuit.
export class Voyage extends Harbor {
  constructor(sea) {
    super({...sea,blocked:p=>{
      const q=this.local(p);
      if (q.x>-68 && q.x<32 && q.z>-131 && q.z<-33) return 'village';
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
      if(Math.abs(this.boat.x-d.x)<=9 && this.boat.z>=d.z-19 && this.boat.z<=d.z)return d.id;
    }
    return this.arrival?'snow':'home';
  }
  get arrival() {
    const {x,z}=this.local(this.boat);
    return Math.abs(x+35)<=11 && z>=-164 && z<=-144;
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
          this.tell(p,'Reverse out, then turn toward the buoys.');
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
    const {x,z,yaw}=this.sea.ports?.get(port)??{...this.pier,yaw:this.yaw};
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
    const pier=extra??this.pier;
    const d=Math.hypot(pier.x-b.x,pier.z-b.z);
    const t=Math.min(1,dt*3/Math.max(d,.001));
    const turn=angle((extra?.yaw??this.yaw)-b.yaw);
    const next={x:b.x+t*(pier.x-b.x),z:b.z+t*(pier.z-b.z),
      yaw:b.yaw+approach(0,turn,dt*1.5)};
    if (this.sea.blocked(next)) {
      this.assist=null;
      this.tell(this.captain,'Back into open water to realign.');
      return;
    }
    Object.assign(b,next);
    if (t===1 && Math.abs(turn)<.03) this.unload(this.assist);
  }
  view(p) {
    return {...super.view(p),ashore:p===this.captain && this.ashore,arrival:this.arrival,dockPort:this.dockPort,
      port:p.port,garage:p.profile.activitySaves.snowbell,pets:p.profile.pets,writes:this.writes};
  }
}
