import {randomUUID} from 'node:crypto';
import {Voyage,onSnow} from './voyage_world.mjs';
import {saveActivity} from '../../game/network/browser/activity_saves.mjs';

const distance=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
const GRACE=60*15, LEASE=60*25;
const foot=(id=0)=>({x:-39.4+(id?(id%2?.58:-.58):0),y:-4.04,z:-145,yaw:Math.PI});

// One process for a local family trial. A reconnect key identifies a temporary
// server profile, never a boat or a seat. No real accounts are attached.
export class Fleet {
  constructor(sea) {
    this.sea=sea;
    this.pier=new Voyage(sea);
    this.ports={home:{...this.pier.boat},snow:{...this.pier.pier,yaw:this.pier.yaw,speed:0}};
    for(const [id,d] of sea.ports??[])this.ports[id]=d.mooring;
    this.tick=0;
    this.players=new Map();
    this.boats=new Set();
    this.pier.blocksCast=rect=>[...this.boats].some(b=>sea.overlaps(b.sim.boat,rect));
    this.berths=new Map();
    this.departures=[];
    this.serial=0;
  }
  spawn(p){
    const d=this.sea.ports?.get(p.port);
    return d?{x:d.spawn[0]+(p.id%2?.6:-.6),z:d.spawn[1],y:.36,yaw:d.shape==='platform'?4.25:0}:foot(p.id);
  }
  // Administrative removal only. Never exposed as a socket command.
  retire(id){
    const def=this.sea.ports?.get(id);
    if(!def)return;
    for(const b of [...this.boats]){
      if(b.lease===id || b.sim.captain.port===id)this.land(b,def.fallback);
    }
    for(const p of this.players.values())if(p.port===id){
      p.port=def.fallback;p.field=false;p.foot=this.spawn(p);p.ready=null;
    }
    this.sea.ports.delete(id);
    delete this.ports[id];
  }
  join(key) {
    let p=this.players.get(key);
    if (p?.online) return null;
    if (!p) {
      p=this.pier.join();
      Object.assign(p,{id:this.players.size+1,key:randomUUID(),boat:null,writes:0,visits:0,foot:foot()});
      const pet='pet-'+p.id;
      p.profile.pets={activeId:pet,owned:[{id:pet,species:p.id%2?'fox':'bunny'}]};
      this.players.set(p.key,p);
    }
    p.online=true;
    p.ready=null;
    p.moved=this.tick;
    if (!p.boat) p.foot=this.spawn(p);
    return p;
  }
  leave(p) {
    if (!p.online) return;
    p.online=false;
    p.expires=this.tick+GRACE;
    p.ready=null;
    this.pier.fishing.close(p);
    const b=p.boat;
    if (!b) return;
    if (b.captain===p || b.pending) {
      this.stop(b);
      if (b.lease && !b.launch) this.release(b);
    }
    b.open=false;
  }
  stop(b) {
    // A cancelled platform approach can still be in its rider choice window.
    b.sim.ashore=false;
    b.sim.boat.speed=0;
    b.sim.input=null;
    b.sim.assist=null;
    b.pending=null;
    b.stay=false;
  }
  release(b) {
    if (this.berths.get(b.lease)===b) this.berths.delete(b.lease);
    b.lease=null;
    b.launch=false;
    b.open=false;
  }
  reserve(b,port,launch) {
    if (this.berths.has(port) && this.berths.get(port)!==b) return false;
    b.lease=port;
    b.launch=launch;
    b.until=this.tick+LEASE;
    this.berths.set(port,b);
    return true;
  }
  remove(p) {
    const b=p.boat;
    if (!b) return;
    if (b.captain===p) b.captain=null;
    else {b.rider=null;b.stay=false;}
    p.boat=null;
    p.ready=null;
    p.foot=this.spawn(p);
    p.moved=this.tick;
    if (!b.captain && !b.rider) {
      // Cosmetic only. The old craft and its lease end on this tick.
      if (this.sea.ports?.get(b.lease)?.shape==='platform' &&
          distance(b.sim.boat,this.ports[b.lease])<1)
        this.departures.push({id:b.id,port:b.lease,start:this.tick});
      this.release(b);
      this.boats.delete(b);
    }
  }
  land(b,port) {
    // A passenger can keep the boat while the captain steps onto the deck.
    // Reuse the ordinary launch timeout so an idle helm cannot hold the pier.
    if (b.pending===port && b.stay && b.rider?.online && this.sea.ports.get(port)?.shape==='platform') {
      const captain=b.captain;
      captain.port=port;captain.visits++;
      this.remove(captain);
      b.captain=b.rider;b.rider=null;
      b.captain.port=port;b.captain.visits++;b.captain.ready=null;
      this.stop(b);
      this.reserve(b,port,true);
      this.message(b.captain,'You have the helm. Reverse away from the pier.');
      return;
    }
    for (const p of [b.captain,b.rider]) {
      if (!p) continue;
      if (p.online && p.port!==port) {
        p.port=port;
        p.visits++;
      }
      this.remove(p);
    }
  }
  message(p,msg) {this.pier.tell(p,msg);}
  atPier(p) {
    if(this.sea.ports?.has(p.port))return distance(p.foot,this.spawn(p))<4.3;
    return p.port==='home' || (distance(p.foot,foot())<4.3 && Math.abs(p.foot.y+4.04)<1);
  }
  board(p,m) {
    if (!this.atPier(p) || this.pier.fishing.visual(p).cast) return this.message(p,'Return to the pier and reel in first.');
    const held=this.berths.get(p.port);
    if (m.op==='ride') {
      if (!held?.open || held.id!==m.boat || held.rider || !held.captain?.online || !held.launch ||
          distance(held.sim.boat,this.ports[p.port])>1 || Math.abs(held.sim.boat.speed)>.1) return;
      p.boat=held;
      held.rider=p;
      held.open=false;
      p.ready=null;
      return;
    }
    if (held || [...this.boats].some(b=>distance(b.sim.boat,this.ports[p.port])<12))
      return this.message(p,'Pier in use. Launch when the berth clears.');
    const sim=new Voyage(this.sea);
    sim.command(sim.join(),{op:'board'});
    sim.boat={...this.ports[p.port]};
    sim.captain.port=p.port;
    const b={id:++this.serial,sim,captain:p,rider:null,open:false,pending:null};
    this.boats.add(b);
    this.reserve(b,p.port,true);
    p.boat=b;
    p.ready=null;
    this.message(p,'Invite a rider or reverse to leave.');
  }
  walk(p,m) {
    // The client resolves terrain. Bound travel on the server and require
    // proximity to the marina even when returning from the activity.
    if (![m.x,m.y,m.z,m.yaw].every(Number.isFinite) || !onSnow(m)) return;
    if (distance(p.foot,m)>Math.min(10,(this.tick-p.moved)*.16+.12)) return;
    if (this.tick===p.moved) return;
    if(distance(p.foot,m)>.01)p.stride=this.tick;
    p.foot={x:m.x,y:m.y,z:m.z,yaw:m.yaw};
    p.moved=this.tick;
  }
  command(p,m) {
    if (!p.online || !m || typeof m!=='object') return;
    const b=p.boat;
    if (!b) {
      if (m.op==='board' || m.op==='ride') return this.board(p,m);
      if (p.port==='home' && m.op==='cast') this.pier.command(p,m);
      const d=this.sea.ports?.get(p.port);
      if(d){
        if(m.op==='home'){p.port=d.fallback;p.visits++;p.foot=foot(p.id);}
        if(m.op==='walk' && [m.x,m.z,m.yaw].every(Number.isFinite) && this.tick>p.moved &&
           distance(p.foot,m)<=Math.min(4,(this.tick-p.moved)*.16+.12)){
          const onPier=Math.abs(m.x)<=2 && m.z>=5.5 && m.z<=d.center[1]-d.z;
          const onLand=Math.hypot(m.x,m.z+d.z-d.center[1])<d.radius-(d.shape==='platform'?1.2:3);
          if(onPier||onLand){
            if(distance(p.foot,m)>.01)p.stride=this.tick;
            p.foot={x:m.x,y:.36,z:m.z,yaw:m.yaw};
            p.moved=this.tick;
          }
        }
        return;
      }
      if (p.port!=='snow') return;
      if (m.op==='walk') this.walk(p,m);
      if (m.op==='home') {p.port='home';p.visits++;p.foot=foot();}
      if (m.op==='garage') {
        const result=saveActivity({save:()=>p.writes++},p.profile,{type:'progress',
          action:'activitySave',requestId:'voyage_001',section:'snowbell',operation:'update',value:m.value});
        if (!result.ok) this.message(p,'Garage update declined.');
      }
      return;
    }
    if (m.boat!==b.id) return;
    const sim=b.sim;
    if (m.op==='ready') {
      p.ready=Object.hasOwn(this.ports,m.port)?m.port:null;
      p.report=this.tick;
      return;
    }
    if (m.op==='tow') {
      // A rider can always leave independently. A captain with a rider must
      // stop first, leaving the rider the helm or an independent rescue.
      if (b.captain===p) {
        this.stop(b);
        b.open=false;
        if (!b.launch) this.release(b);
      }
      this.remove(p);
      return;
    }
    if (m.op==='take' && b.rider===p && !b.captain?.online) {
      if (b.captain) this.remove(b.captain);
      b.captain=p;
      b.rider=null;
      b.open=false;
      this.stop(b);
      return;
    }
    if (m.op==='stay' && b.rider===p && b.captain?.online && this.atPlatform(b)) {
      b.stay=!b.stay;
      return;
    }
    if (b.captain!==p) return;
    if (m.op==='invite' && b.launch && !b.rider && distance(sim.boat,this.ports[p.port])<1 && Math.abs(sim.boat.speed)<.1)
      b.open=!b.open;
    if (m.op==='swap' && b.rider?.online && !b.pending) {
      this.stop(b);
      [b.captain,b.rider]=[b.rider,p];
    }
    if (m.op==='cancel' && b.pending) {
      this.stop(b);
      if (!b.launch) this.release(b);
    }
    if (b.pending) return;
    if (m.op==='input') sim.command(sim.captain,m);
    if (m.op==='dock' && sim.ready) {
      const dest=sim.dockPort;
      if (!this.reserve(b,dest,false)) return this.message(p,'Dock busy. Wait outside or turn back.');
      const keep=b.stay && this.sea.ports?.get(dest)?.shape==='platform';
      this.stop(b);
      b.stay=keep;
      b.pending=dest;
      // Even a point-blank docking gives the rider a moment to choose.
      b.choiceUntil=this.tick+(b.rider && this.atPlatform(b)?180:0);
    }
  }
  atPlatform(b) {
    return !b.launch && this.sea.ports?.get(b.sim.dockPort)?.shape==='platform';
  }
  advance() {
    this.tick++;
    while(this.departures.length && this.tick-this.departures[0].start>=480)this.departures.shift();
    this.pier.advance();
    for (const p of this.players.values()) if (!p.online && p.boat && this.tick>=p.expires) this.remove(p);
    for (const b of this.boats) {
      const s=b.sim;
      if(b.stay && !b.pending && !this.atPlatform(b))b.stay=false;
      if (b.launch && distance(s.boat,this.ports[b.lease])>16) this.release(b);
      if (b.lease && this.tick>=b.until) {
        if (b.launch) this.land(b,b.lease);
        else {this.stop(b);this.release(b);}
        continue;
      }
      if (!b.captain?.online) continue;
      if (b.pending) {
        if ([b.captain,b.rider].some(p=>p && (!p.online || p.ready!==b.pending || this.tick-p.report>90))) continue;
        if (!s.assist && !s.ashore) {
          s.command(s.captain,{op:'dock',safe:b.pending});
          if (!s.assist) {this.stop(b);this.release(b);continue;}
        }
        if (!s.ashore) s.advance();
        if (s.ashore || !s.captain) {
          if(this.tick>=b.choiceUntil || b.stay)this.land(b,b.pending);
        }
        else if (!s.assist) {this.stop(b);this.release(b);}
      } else {
        const old={...s.boat};
        s.advance();
        if (Math.abs(s.boat.speed)>.1) b.open=false;
        for (const [port,owner] of this.berths) {
          const origin=this.ports[port];
          if (owner!==b && distance(s.boat,origin)<12 && distance(s.boat,origin)<distance(old,origin)) {
            s.boat={...old,speed:0};
            this.message(b.captain,'Berth busy. Hold outside the pier.');
          }
        }
      }
    }
  }
  view(p) {
    const b=p.boat, s=b?.sim??this.pier;
    const held=this.berths.get(p.port);
    const boat=b?s.boat:this.ports[p.port];
    const departures=this.departures.filter(d=>this.ports[d.port] && distance(boat,this.ports[d.port])<125);
    const riders=[...this.players.values()].filter(q=>q.online).map(q=>({
      id:q.id,port:q.port,boat:q.boat?.id??0,seat:q.boat?(q.boat.captain===q?1:2):0,
      foot:q.foot,moving:this.tick-q.stride<10,pet:q.pet??q.profile.pets.owned[0]?.species??''
    }));
    return {...s.view(b?s.captain:p),tick:this.tick,boat,port:p.port,ashore:!b && p.port==='snow',
      ...(this.sea.ports?.size?{stops:[...this.sea.ports.keys()]}:{}),
      helm:b?.captain===p,aboard:!!b,craft:b?.id??0,player:p.id,
      ...(departures.length?{departures}:{}),
      ...(b && this.atPlatform(b)?{platform:true,stay:!!b.stay}:{}),
      open:!!b?.open,invite:held?.open?held.id:0,busy:!!held || [...this.boats].some(q=>distance(q.sim.boat,this.ports[p.port])<12),spawn:p.foot.x,
      passenger:!!b?.rider?.online,adrift:!!b && !b.captain?.online,
      canInvite:!!b?.launch && !b.rider && distance(boat,this.ports[b.lease])<1 && Math.abs(boat.speed)<.1,
      pending:b?.pending??'',waiting:!!b?.pending && !s.assist && !s.ashore,
      taken:!!held,cast:!!this.pier.fishing.visual(p).cast,visits:p.visits,
      notice:this.tick<p.until?p.notice:'',garage:p.profile.activitySaves.snowbell,pets:p.profile.pets,writes:p.writes,
      riders,ships:[...this.boats].map(q=>({id:q.id,...q.sim.boat}))};
  }
}
