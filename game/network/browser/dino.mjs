import {randomInt} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {Drive,prizes,mult} from './dino_run.mjs';

import {Field,DIG,TOW,MAX_COMMAND} from './dino_field.mjs';
const track=m=>m===DIG?'bones':m===TOW?'tows':'cleared';
const day=()=>Math.floor(Date.now()/86400000);
function book(profile){
  const raw=profile.dino??{};
  const read=(k,limit)=>Number.isSafeInteger(raw[k])&&raw[k]>=0&&raw[k]<=limit?raw[k]:0;
  const p={cleared:read('cleared',127),tows:read('tows',127),amber:read('amber',1e9),shots:read('shots',16383),eggs:read('eggs',16383),
    bones:read('bones',127),best:read('best',1000000),day:read('day',1e6),week:read('week',1e6),paint:read('paint',3)};
  p.mount=read('mount',127)&p.bones;
  p.hatch=read('hatch',16383)&p.eggs;
  p.fed=read('fed',16383)&p.hatch;
  p.released=read('released',16383)&p.fed;
  return p;
}
function write(store,profile,p,stars=0){
  const original=profile.dino,balance=profile.stars??0;
  if(!Number.isSafeInteger(balance+stars))return false;
  profile.dino=p;
  if(!store)return true;
  profile.stars=balance+stars;
  try{store.save();return true;}
  catch{
    // A filesystem notification may fail after a successful atomic rename.
    try{
      const disk=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];
      if(disk?.stars===profile.stars&&JSON.stringify(disk.dino)===JSON.stringify(p))return true;
    }catch{}
    if(original===undefined)delete profile.dino;else profile.dino=original;
    profile.stars=balance;return false;
  }
}
const available=(p,m,l)=>m===3?p.cleared===127:l===0||!!(p[track(m)]&(1<<(l-1)));
function care(store,profile,cmd){
  const p=book(profile),id=cmd%16,bit=1<<id,action=Math.floor(cmd/16);
  const key=['hatch','fed','released','mount','paint'][action];
  if(!key)return false;
  if(action===4){
    if(id>3||p.amber<[0,100,400,1000][id])return false;
    if(p.paint===id)return true;
    p.paint=id;
  }else{
    if(!(p[['eggs','hatch','fed','bones'][action]]&bit))return false;
    if(p[key]&bit)return true;
    p[key]|=bit;
  }
  return write(store,profile,p);
}
export function settle(store,profile,r,slot,depth,now,previous=0){
  if(!r.done||!r.win||r.credit[slot]<2)return {ok:true,earned:0,gain:0};
  const p=book(profile),bit=1<<r.tier;
  if(!available(p,r.mode,r.level))return {ok:false,earned:0,gain:0};
  let stars=0;
  if(r.mode!==3&&!(p[track(r.mode)]&bit)){stars+=prizes[r.tier];p[track(r.mode)]|=bit;}
  if(r.shots&&r.shots&(r.shots-1)&&now>p.day){stars+=2;p.day=now;}
  const week=Math.floor((now+3)/7);
  if(r.saves>=4&&week>p.week){stars+=5;p.week=week;}
  if(!store)stars=0;
  // Continuing a streak must beat the last leg even on a sparse course.
  const gain=Math.max(depth?previous+5:0,Math.floor((r.amber+10*(r.tier+1))*mult[Math.min(4,depth)]/2));
  p.amber=Math.min(1e9,p.amber+Math.ceil(gain/2));
  p.eggs|=r.eggs;p.bones|=r.bones;p.shots|=r.shots;
  if(r.mode===3)p.best=Math.max(p.best,depth+1);
  if(!write(store,profile,p,stars))return {ok:false,earned:0,gain:0};
  return {ok:true,earned:stars,gain};
}
export function createDino({store,send,describe,present}){
  let lobby=null;
  const seated=new Map(),groups=new Set();
  const reply=(p,data)=>send(p.ws,{type:'dino',...data});
  const valid=p=>p?.profile&&p.zone==='dino'&&present(p);
  const card=(p,action='book',extra={})=>reply(p,{action,book:book(p.profile),stars:p.profile.stars??0,today:day(),ok:true,...extra});
  function publish(g){
    const people=g.seats.map(s=>({...describe(s.p),paint:book(s.p.profile).paint}));
    g.seats.forEach(({p},slot)=>reply(p,{action:g.run?'start':'lobby',slot,people,level:g.level,mode:g.mode,seed:g.seed,
      depth:g.depth,hp:g.hp,shared:g.shared}));
  }
  function start(g){
    g.seed=randomInt(1,1000000);
    const Game=g.mode>=DIG?Field:Drive;
    g.run=new Game(g.level,g.mode,g.seed,g.seats.length);
    g.run.hp=g.hp;
    g.paused=false;
    for(const s of g.seats){s.held=0;s.edge=0;s.picks=[];s.ready=false;}
    publish(g);
  }
  function advance(g){
    if(!g.run?.done||!g.seats.every(s=>!s.p||s.ready))return;
    g.seats=g.seats.filter(s=>s.p);
    g.depth++;
    g.level++;
    g.hp=Math.min(4,g.run.hp+1);
    start(g);
  }
  function leave(p){
    const g=seated.get(p);
    if(!g)return;
    seated.delete(p);
    g.seats.find(s=>s.p===p).p=null;
    if(!g.seats.some(s=>s.p)){
      groups.delete(g);
      if(lobby===g)lobby=null;
    }else if(!g.run){g.seats=g.seats.filter(s=>s.p);publish(g);}
    else if(!g.settling)advance(g);
  }
  function handle(p,m){
    if(m.action==='leave')return leave(p);
    if(!valid(p))return;
    if(m.action==='book')return card(p);
    if(!Number.isInteger(m.cmd)||m.cmd<0||m.cmd>(m.action==='drive'?MAX_COMMAND:127))return;
    const g=seated.get(p);
    if(!g){
      if(m.action==='care')return card(p,'book',{ok:care(store,p.profile,m.cmd),care:m.cmd});
      if(!['join','solo'].includes(m.action))return;
      const shared=m.action==='join';
      if(shared&&lobby&&(lobby.run||lobby.seats.length>=4))return reply(p,{action:'busy'});
      const crew=shared&&lobby||{shared,mode:Math.floor(m.cmd/8),level:m.cmd%8,depth:0,seed:1,hp:4,seats:[]};
      if(crew.mode>TOW||crew.level>6||crew.mode===3&&crew.level!==6||!available(book(p.profile),crew.mode,crew.level))
        return reply(p,{action:'locked'});
      if(shared)lobby=crew;
      seated.set(p,crew);groups.add(crew);
      crew.seats.push({p,cargo:0,previous:0});
      if(shared)publish(crew);else start(crew);
      return;
    }
    const seat=g.seats.find(s=>s.p===p);
    if(!g.run){
      if(m.action==='start'&&g.seats[0].p===p)start(g);
    }else if(g.run.done){
      if(m.action==='bank'){
        const data=book(p.profile);
        data.amber=Math.min(1e9,data.amber+seat.cargo);
        const ok=write(store,p.profile,data);
        card(p,'bank',{ok,cargo:seat.cargo});
        if(ok)leave(p);
      }else if(m.action==='push'&&(g.level<6||g.mode===3)&&g.depth<999999){
        seat.ready=true;advance(g);
      }
    }else if(m.action==='pause'&&!g.shared)g.paused=m.cmd===1;
    else if(g.mode===DIG){
      if(m.action==='pick'&&m.cmd>0&&m.cmd<=57&&seat.picks.length<6)seat.picks.push(m.cmd);
    }else if(m.action==='drive'&&m.cmd<=(g.mode===TOW?MAX_COMMAND:31)){
      seat.held=m.cmd;
      // Preserve the last drag position if a release arrives before the next frame.
      if(g.mode===TOW&&m.cmd>>5)seat.edge=(seat.edge&24)|(m.cmd&~31);
      seat.edge|=m.cmd&24;
    }
  }
  function tick(){
    for(const g of groups){
      for(const s of [...g.seats])if(s.p&&!valid(s.p))leave(s.p);
      const r=g.run;
      if(!groups.has(g)||!r||r.done||g.paused)continue;
      const inputs=g.seats.map(s=>{
        const v=g.mode===DIG?(s.picks.shift()??0):s.held|s.edge;s.edge=0;
        return s.p?v:-1;
      });
      r.step(inputs);
      g.settling=true;
      g.seats.forEach((seat,i)=>{
        const p=seat.p;
        if(!p)return;
        reply(p,{action:'step',frame:r.tick+50,inputs});
        if(!r.done)return;
        const result=settle(store,p.profile,r,i,g.depth,day(),seat.previous);
        seat.previous=result.gain;
        if(result.gain)seat.cargo+=Math.floor(result.gain/2);
        card(p,'result',{...result,cargo:seat.cargo});
        if(!result.gain)leave(p);
      });
      g.settling=false;
    }
  }
  return {handle,tick,leave};
}
