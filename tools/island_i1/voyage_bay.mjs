// I5 loopback trial. The server owns one shared Courier and its two seats.
// The first disposable profile has finished Air Mail. No client grants stamps.
import {randomUUID} from 'node:crypto';
import {dt} from './helm_world.mjs';
const clamp=(v,l,h)=>Math.min(h,Math.max(l,v));
const angle=v=>Math.atan2(Math.sin(v),Math.cos(v));
export const field={x:-26.8,y:.055,z:-132};
export const boostSpeed=22.5;
const parked=()=>({...field,y:field.y+.04,z:field.z+32,yaw:0,bank:0,pitch:0,speed:0});
const axis=v=>Number.isFinite(v)?clamp(v,-1,1):0;

export class Bay {
  constructor(sea){
    this.snow=sea.chart.snow;
    this.tick=0;
    this.players=new Map();
    this.reset();
  }
  reset(){
    this.plane=parked();
    this.phase='parked';
    this.pilot=this.rider=null;
    this.invite=false;
    this.input={};
    this.limit=false;
    this.level=36;
  }
  join(key){
    let p=this.players.get(key);
    if(p?.online)return null;
    if(!p){
      const id=this.players.size+1;
      p={id,key:randomUUID(),profile:{airMail:id===1?3:0}};
      this.players.set(p.key,p);
    }
    p.online=true;
    p.safe=0;
    return p;
  }
  leave(p){
    p.online=false;
    if(p===this.pilot)this.reset();
    if(p===this.rider)this.rider=null;
  }
  ready(p){return p && p.safe>this.tick}
  safe(){return this.ready(this.pilot)&&(!this.rider||this.ready(this.rider))}
  linedUp(){
    const b=this.plane;
    return this.phase==='fly' && Math.abs(b.x-field.x)<14 && b.z>=field.z-125 && b.z<=field.z-64 &&
      Math.cos(b.yaw)<-.89 && b.y<=48 && this.safe();
  }
  command(p,m){
    if(!p.online||!m)return;
    if(m.op==='ready'){p.safe=m.clear===true?this.tick+60:0;return}
    if(m.op==='pilot'&&!this.pilot&&p.profile.airMail===3&&this.ready(p)){this.pilot=p;return}
    if(m.op==='ride'&&this.invite&&p!==this.pilot&&this.ready(p)){
      this.rider=p;this.invite=false;return;
    }
    if(m.op==='home'&&p===this.rider){this.rider=null;return}
    if(p!==this.pilot)return;
    switch(m.op){
      case 'home':this.reset();break;
      case 'invite':if(this.phase==='parked'&&!this.rider)this.invite=!this.invite;break;
      case 'launch':
        if(this.phase==='parked'&&this.safe()){
          this.invite=false;this.phase='roll';this.began=this.tick;
        }
        break;
      case 'land':
        if(this.linedUp()){
          this.phase='final';this.entry={...this.plane};this.began=this.tick;
        }
        break;
      case 'input':
        this.input={turn:axis(m.turn),climb:axis(m.climb),boost:m.boost===true,expires:this.tick+20};
    }
  }
  // The high shelf clears even the 81 m backdrop peaks. Its rising edge is
  // shallower than the climb possible at full boost, in either direction.
  floor(b){
    const distance=Math.hypot(b.x-this.snow[0],b.z-this.snow[1]);
    return clamp(98-(distance-322)*.31,30,98);
  }
  advance(){
    this.tick++;
    const b=this.plane;
    if(this.phase==='parked')return;
    if(this.phase==='roll'){
      const t=Math.min(1,(this.tick-this.began)/270);
      b.z=field.z+32-58*t*t*(2-t);
      b.speed=14.5*Math.min(1,t*1.8);
      const u=Math.max(0,(t-.28)/.72);
      b.y=field.y+.04+13*u*u*(3-2*u);
      b.pitch=.28*Math.sin(Math.PI*u);
      if(t===1)this.phase='fly';
      return;
    }
    if(this.phase==='final'){
      if(!this.safe()){
        this.phase='fly';this.level=36;return;
      }
      const a=this.entry, length=field.z+25-a.z;
      // Hold speed through the approach, then brake uniformly on the strip.
      const speed=Math.max(14.5,a.speed), duration=(length+32)/speed;
      const t=Math.min(1,(this.tick-this.began)*dt/duration);
      const advance=t*(length+32), braking=Math.max(0,advance-length+32)/64;
      const u=Math.min(1,t*2), blend=u*u*(3-2*u);
      b.x=a.x+(field.x-a.x)*blend;
      b.z=a.z+advance-32*braking**2;
      b.y=field.y+.04+(a.y-field.y-.04)*(1-Math.min(1,t*1.5))**2;
      b.yaw=a.yaw+angle(Math.PI-a.yaw)*blend;
      b.pitch=-.23*Math.sin(Math.PI*Math.min(1,1.5*t));
      b.bank=a.bank*(1-blend);
      b.speed=speed*(1-braking);
      if(t===1)this.reset();
      return;
    }
    const cmd=this.input.expires>this.tick?this.input:{turn:0,climb:0};
    let turn=cmd.turn;
    // Soft return at the flight chart edge, independent of the sailing polygon.
    const x=clamp(b.x,-690,355), z=clamp(b.z,-350,1150);
    this.limit=b.x!==x||b.z!==z;
    if(this.limit){
      const error=angle(Math.atan2(b.x+150,b.z-360)-b.yaw);
      turn=clamp(error*2,-1,1);
    }
    b.yaw=angle(b.yaw+turn*1.45*dt);
    b.bank+=(turn*.69-b.bank)*.09;
    b.speed+=((cmd.boost?boostSpeed:14.5)-b.speed)*.05;
    b.x-=Math.sin(b.yaw)*b.speed*dt;
    b.z-=Math.cos(b.yaw)*b.speed*dt;
    this.level=clamp(this.level+cmd.climb*10*dt,30,130);
    const rise=clamp((Math.max(this.level,this.floor(b))-b.y)*3,-8,10);
    b.y+=rise*dt;
    b.pitch+=(rise*.032-b.pitch)*.08;
  }
  view(p){
    return {tick:this.tick,plane:this.plane,phase:this.phase,license:p.profile.airMail===3,
      pilot:p===this.pilot,rider:p===this.rider,busy:!!this.pilot,pair:!!this.rider,
      invite:this.invite,clear:!!this.safe(),land:this.linedUp(),limit:this.limit};
  }
}
