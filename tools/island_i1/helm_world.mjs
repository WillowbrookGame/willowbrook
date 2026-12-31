// All distances in Town metres. Yaw zero points south, positive turns to port.
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {createPreviewFishing} from '../../game/network/browser/fishing_progress_preview.mjs';

export const dt = 1/60;
const berth = {x:-48, z:151, yaw:Math.PI, speed:0};
const clamp = (x,a,b)=>Math.max(a,Math.min(x,b));
const approach = (a,b,d)=>a+clamp(b-a,-d,d);
const angle = a=>Math.atan2(Math.sin(a),Math.cos(a));

// Nearest point on the closed shoreline. Use parity for concave corners.
export function polygon(points) {
  const edges = points.map(([x,z],i)=>{
    const [u,v] = points[(i+1)%points.length];
    const dx=u-x, dz=v-z;
    return {x,z,dx,dz,v,len2:dx*dx+dz*dz};
  }).filter(e=>e.len2>0);
  return p=>{
    let best=Infinity, nx=0, nz=0, inside=false;
    for (const e of edges) {
      const x=p.x-e.x,z=p.z-e.z;
      if ((e.z>p.z)!=(e.v>p.z) && x<z*e.dx/e.dz) inside=!inside;
      const f=clamp((x*e.dx+z*e.dz)/e.len2,0,1);
      const u=x-e.dx*f,v=z-e.dz*f,d=u*u+v*v;
      if (d<best) { best=d; nx=u; nz=v; }
    }
    const d=Math.sqrt(best);
    return {gap:inside?d:-d,nx:nx/(d||1),nz:nz/(d||1)};
  };
}

export function loadSea(folder,extended=false,runway=extended,compact=false) {
  const read=name=>JSON.parse(readFileSync(join(folder,name+'.json'),'utf8'));
  const chart=read('geography'), survey=read('survey'), routes=read(compact?'connected_routes':'routes');
  // Keep the I1 chart intact when the optional routes are disabled.
  const ports=new Map();
  if(extended){
    const {eastRim,islands}=read('voyage_ports');
    chart.limit=chart.limit.flatMap(([x,z],i)=>x>0 && z>360 && z<700?
      (chart.limit[i-1][1]<=360?eastRim:[]):[[x,z]]);
    for(const def of islands){
      const [x,z]=def.dock;
      if(!/^[a-z][a-z0-9_]*$/.test(def.id)||['home','snow'].includes(def.id)||ports.has(def.id)||
        def.fallback!=='home'||!def.transport.includes('boat')||x!==def.center[0]||
        z>def.center[1]-def.radius-12||def.spawn[1]<5||def.spawn[1]>8||Math.abs(def.spawn[0])>1)
        throw Error('Invalid island or north pier: '+def.id);
      // Keep the pier origin fixed for walkers. The hull lies parallel to
      // the west edge with its stern pointing back out to open water.
      const [dx,dz]=def.berth;
      ports.set(def.id,{...def,x,z,yaw:0,speed:0,mooring:{x:x+dx,z:z+dz,yaw:0,speed:0}});
    }
  }
  const width=Math.max(-survey.hull_min[0],survey.hull_max[0]);
  const length=Math.max(-survey.hull_min[2],survey.hull_max[2]);
  const radius=Math.hypot(width,length);
  const shore=polygon(read('coast')), boundary=polygon(chart.limit);
  const [cx,cz,degrees]=chart.snow;
  const c=Math.cos(degrees*Math.PI/180), s=Math.sin(degrees*Math.PI/180);
  // Match the rendered channel. The two reduced peaks still have visible
  // shelves, so only the peaks actually removed for the runway disappear.
  const omit=new Set(routes.omit);
  const basin=JSON.parse(readFileSync(new URL('./voyage_basin.json',import.meta.url)));
  if (runway) {
    for(const id of basin.runwayOmissions) omit.add(id);
  }
  const rocks=[[0,0,69],...survey.peaks.filter((_,i)=>!omit.has(i)),
    ...survey.floes,...survey.supports.map(([x,,z])=>[x,z,2.2])];
  for (const [[x,,z],[u,,v],w] of survey.track)
    rocks.push([(x+u)/2,(z+v)/2,w+Math.hypot(x-u,z-v)/2+.4]);
  const docks=Object.values(routes.fixed);
  function overlaps(p,[x,z,w,d]) {
    // Four separating axes for the rotated hull and fixed pier.
    const a=Math.sin(p.yaw),b=Math.cos(p.yaw),X=x-p.x,Z=z-p.z;
    return Math.abs(X)<=w/2+width*Math.abs(b)+length*Math.abs(a)
      && Math.abs(Z)<=d/2+width*Math.abs(a)+length*Math.abs(b)
      && Math.abs(X*b-Z*a)<=width+(w*Math.abs(b)+d*Math.abs(a))/2
      && Math.abs(X*a+Z*b)<=length+(w*Math.abs(a)+d*Math.abs(b))/2;
  }
  function blocked(p) {
    for(const d of ports.values()){
      if(Math.hypot(p.x-d.center[0],p.z-d.center[1])<d.radius+radius ||
        overlaps(p,[d.x,(d.z+5+d.center[1])/2,5,d.center[1]-d.z-5]))return 'shore';
    }
    if (p.z<59.8+radius) return 'mainland';
    if (p.z<190 && Math.abs(p.x)<105) {
      if (shore(p).gap>=-radius-1.1) return 'sand';
      if (docks.some(r=>overlaps(p,r))) return 'pier';
    }
    if (Math.hypot(p.x-cx,p.z-cz)<320) {
      const x=(p.x-cx)*c+(p.z-cz)*s,z=(p.z-cz)*c-(p.x-cx)*s;
      if(overlaps({x,z,yaw:(p.yaw??0)+degrees*Math.PI/180},basin.finger))return 'marina';
      if (rocks.some(([u,v,r])=>(u-x)**2+(v-z)**2<=(radius+r)**2)) return 'ice';
      for (const [u,v,w,d] of [routes.marina,[-35,-128,4,13]])
        if (Math.abs(u-x)<radius+w/2 && Math.abs(v-z)<radius+d/2) return 'marina';
    }
    return '';
  }
  function edge(p) {
    const e=boundary(p);
    e.gap-=radius;
    const narrow=clamp((115-p.z)/22,0,1)*clamp((145-Math.abs(p.x))/40,0,1);
    e.warn=chart.warningMetres*(1-narrow)+7*narrow;
    e.slow=chart.slowOutwardMetres*(1-narrow)+4*narrow;
    const outward=-p.speed*(Math.sin(p.yaw)*e.nx+Math.cos(p.yaw)*e.nz);
    e.warning=e.gap<e.warn && (narrow<.99 || outward>.3 || e.gap<2);
    return e;
  }
  for(const d of ports.values())if(blocked(d.mooring)||edge(d.mooring).gap<20)throw Error('Unsafe dock: '+d.id);
  return {chart,edge,blocked,overlaps,routes,ports};
}

export class Harbor {
  constructor(sea) {
    this.sea=sea;
    this.tick=0;
    this.guests=new Set();
    this.serial=0;
    this.reset();
    // No accounts or persistence. Only the in-memory pier cast is exposed.
    this.fishing=createPreviewFishing({save(){throw Error('No saves in the harbor');}},{
      clock:()=>this.now,
      offshoreHull:p=>this.blocksCast([-5-p.x,144-p.z,.25,.25])
    });
  }
  blocksCast(rect) {return this.sea.overlaps(this.boat,rect);}
  get now() {return this.tick*1000*dt;}
  reset() {
    this.boat={...berth};
    this.captain=null;
    this.input=null;
    this.assist=null;
    this.obstacle='';
  }
  join() {
    // The I2 test starts on the charter pier. Clients cannot set their pose.
    const p={zone:'beach',x:37.5,y:0,z:-8.5,grounded:true,updated:this.now,
      profile:{},fishingEquipped:true,notice:'',until:0};
    this.guests.add(p);
    return p;
  }
  leave(p) {
    this.guests.delete(p);
    this.fishing.close(p);
    if (this.captain===p) this.reset();
  }
  get near() {
    const {x,z}=this.boat;
    return Math.abs(x+48)<=10 && z>=162 && z<=176;
  }
  get ready() {
    return !this.assist && Math.abs(this.boat.speed)<2 &&
      (this.near || (Math.abs(this.boat.x+48)<.9 && this.boat.z>=150 && this.boat.z<162));
  }
  tell(p,text) {
    p.notice=text;
    p.until=this.tick+165;
  }
  command(p,m) {
    if (!this.guests.has(p) || !m || typeof m!=='object') return;
    if (m.op==='input') {
      if (p!==this.captain || this.assist || ![-1,0,1].includes(m.throttle)
          || !Number.isFinite(m.steer) || Math.abs(m.steer)>1 || typeof m.brake!=='boolean') return;
      this.input={...m,tick:this.tick};
      return;
    }
    if (m.op==='cast' && p!==this.captain) {
      const cancel=!!this.fishing.visual(p).cast;
      const r=this.fishing.apply(p,{operation:cancel?'cancel':'cast',requestId:'piercast'+(++this.serial),
        ...(cancel?{}:{x:43,z:-7})});
      this.tell(p,r.text);
    } else if (m.op==='board') {
      if (this.captain) return this.tell(p,'Charter in use. Wait for its return.');
      if (this.fishing.visual(p).cast) return this.tell(p,'Reel in your line before boarding.');
      this.captain=p;
      this.input=null;
      this.tell(p,'Reverse clear of the pier, then turn.');
    } else if (p===this.captain && m.op==='tow') {
      this.reset();
      this.tell(p,'Towed safely to Willowbrook.');
    } else if (p===this.captain && m.op==='dock') {
      if (!this.ready) return this.tell(p,'Slow down just south of the berth.');
      // First center in open water, then enter the narrow slot bow first.
      this.assist=this.near?'align':'enter';
      this.boat.speed=0;
      this.input=null;
    }
  }
  dock() {
    const b=this.boat;
    const x=approach(b.x,-48,dt*3);
    const yaw=b.yaw+clamp(angle(Math.PI-b.yaw),-dt*1.5,dt*1.5);
    const z=this.assist==='enter'?approach(b.z,151,dt*3):b.z;
    if (this.sea.blocked({x,z,yaw})) {
      this.assist=null;
      this.tell(this.captain,'Back out a little farther and try again.');
      return;
    }
    Object.assign(b,{x,z,yaw});
    if (x===-48 && Math.abs(angle(yaw-Math.PI))<.001) {
      this.assist='enter';
      if (z===151) {
        this.tell(this.captain,'Welcome back to the pier!');
        this.reset();
      }
    }
  }
  move() {
    const b=this.boat,e=this.sea.edge(b);
    const {throttle,steer,brake}=this.input && this.tick-this.input.tick<=18?
      this.input:{throttle:0,steer:0,brake:true};
    const target=brake?0:throttle>0?14.5:throttle*5;
    b.speed=approach(b.speed,target,dt*(brake?12:throttle?5:2.6));
    let yaw=angle(b.yaw+steer*dt*(1.55-.035*Math.abs(b.speed)));
    const sign=b.speed<0?-1:1;
    const inward=angle(Math.atan2(e.nx,e.nz)-yaw-(sign<0?Math.PI:0));
    // Only correct a boat driving out. A parallel pass keeps its full velocity.
    if (e.gap<2 && Math.cos(inward)<-.001 && b.speed!==0)
      yaw+=Math.sign(inward)*dt*1.8;
    if (this.sea.blocked({...b,yaw})) yaw=b.yaw;
    let vx=b.speed*Math.sin(yaw),vz=b.speed*Math.cos(yaw);
    const cut=Math.min(0,vx*e.nx+vz*e.nz)*(1-clamp(e.gap/e.slow,0,1));
    vx-=cut*e.nx; vz-=cut*e.nz;
    const next={x:b.x+dt*vx,z:b.z+dt*vz,yaw};
    this.obstacle=this.sea.blocked(next);
    b.yaw=yaw;
    if (!this.obstacle && this.sea.edge(next).gap>=0) Object.assign(b,next);
    else b.speed=0;
  }
  advance() {
    this.tick++;
    if (this.assist) this.dock();
    else if (this.captain) this.move();
    for (const p of this.guests) {
      p.updated=this.now;
      if (!this.fishing.visual(p).cast) continue;
      this.fishing.update(p,this.now);
      if (!this.fishing.visual(p).cast) this.tell(p,'Line returned. Cast again in clear water.');
    }
  }
  view(p) {
    const e=this.sea.edge(this.boat);
    return {tick:this.tick,boat:this.boat,helm:this.captain===p,taken:!!this.captain,
      assist:this.assist,near:this.near,ready:this.ready,warning:e.warning,
      gap:e.gap,obstacle:this.obstacle,cast:!!this.fishing.visual(p).cast,
      notice:this.tick<p.until?p.notice:''};
  }
}
