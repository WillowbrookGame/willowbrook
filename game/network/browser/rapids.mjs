// Authoritative 20 Hz mirror of game/rapids/river.gd. Clients only choose
// a raft and send controls. test_rapids.mjs replays the native fixtures.
import {randomInt} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {hasCompletedPaddleHunt} from './woods.mjs';

const {abs,min,max,floor}=Math;
const TURN=3, STROKE=4, THROW=8, BRACE=16, POWER=32;
const clamp=(v,lo,hi)=>min(hi,max(lo,v));
export class River {
  constructor(mode,seed,count,cave){
    Object.assign(this,{mode,seed,count,cave,tick:-60,done:false});
    this.boats=Array.from({length:mode===2?4:1},(_,slot)=>({
      slot,s:0,x:mode===2?[-166,166,-498,498][slot]:0,v:0,dx:0,branch:0,hull:3,
      air:0,flight:0,spin:0,spins:0,jet:0,shield:0,slow:0,stroke:0,prev:0,cast:0,splash:0,braced:0,
      sent:0,syncs:0,hits:0,gems:0,gift:0,saved:0,mask:0,firstReach:0,finish:0,next:1,castTarget:0
    }));
    this.previous=[0,0,0,0];this.paddled=[-100,-100,-100,-100];this.contributions=[0,0,0,0];
  }
  value(n){
    const a=(this.seed+n*719+floor(n/12)*6719)%2147483647;
    return ((a*48271)%2147483647*48271)%2147483647;
  }
  kind(n){
    const region=floor(n/12)%6;
    const hazard=region===1?'log':region===4?'whirl':['rock','log','whirl'][this.value(n)%3];
    if([1,11].includes(n%12)&&n>12&&[1,4].includes(region)&&floor(this.value(n)/91)%3)
      return region===1?'log':'whirl';
    return [this.mode===1&&n>=24?'rock':'arch','surf','save',hazard,'fork','gem','drop','gem','crate',hazard,'save','surf'][n%12];
  }
  lane(n){return n===2?0:(floor(this.value(n)/71)%3-1)*435;}
  obstacle(n,t){return this.kind(n)==='log'?475-abs((t*9+this.value(n))%1900-950):this.lane(n);}
  cpu(b){
    const n=b.next,type=this.kind(n);
    let aim=this.lane(n);
    if(['rock','whirl','log'].includes(type))aim=this.obstacle(n,this.tick+14)>0?-440:440;
    if(type==='fork')aim=(floor(this.value(n+b.slot)/123)%3-1)*415;
    if(['gem','drop','crate'].includes(type))aim=0;
    const err=aim-b.x-b.dx*3;
    let cmd=err< -70?1:err>70?2:0;
    if((this.tick+b.slot*5)%18===0)cmd|=STROKE;
    if(type==='save'&&abs(b.x-aim)<260&&n*2500-b.s<790)cmd|=THROW;
    if(b.air>0&&b.air<6)cmd|=BRACE;
    if(b.gift&&this.tick%41===b.slot)cmd|=POWER;
    return cmd;
  }
  step(inputs){
    if(this.done||++this.tick<=0)return;
    const throws=[];
    let combined=0,presses=0,strokes=0,live=0,steer=0;
    for(let i=0;i<this.count;i++){
      const cmd=inputs[i]??-1;
      if(cmd<0||(this.mode===2&&this.boats[i].finish))continue;
      presses|=cmd&~this.previous[i]&60;
      if(cmd&THROW&&!(this.previous[i]&THROW))throws.push(i);
      live++;steer+=Number(!!(cmd&2))-(cmd&1);combined|=cmd&60;
      if(cmd&STROKE&&!(this.previous[i]&STROKE)&&this.tick-this.paddled[i]>=7){
        this.paddled[i]=this.tick;this.contributions[i]++;
      }
      if(this.tick-this.paddled[i]<5)strokes++;
      this.previous[i]=cmd;
    }
    if(steer)combined|=steer<0?1:2;
    for(const b of this.boats){
      if(b.finish)continue;
      const bot=this.mode===2&&(inputs[b.slot]??-1)<0;
      if(this.mode!==2&&live>1&&strokes===live&&b.sent<this.tick-10){
        b.sent=this.tick;b.syncs++;b.jet=max(b.jet,27);
      }
      const rescued=b.saved;
      const cmd=bot?this.cpu(b):this.mode===2?inputs[b.slot]:combined;
      this.drive(b,cmd,bot,this.mode===2?cmd&~b.prev:presses);
      if(b.saved>rescued)for(const i of throws)if(this.mode!==2||i===b.slot)this.contributions[i]++;
    }
    this.done=this.boats.every(b=>b.finish);
  }
  drive(b,cmd,bot,edge){
    b.prev=cmd;
    for(const k of ['stroke','jet','slow','shield','cast','splash','braced'])if(b[k])b[k]--;
    if(edge&BRACE)b.braced=14;
    if(b.air){
      b.air--;
      if(edge&STROKE&&!b.spin&&b.air>5)b.spin=b.air;
      if(!b.air){
        b.splash=10;
        if(cmd&BRACE){if(b.spin)b.spins++;b.jet=max(b.jet,b.spin?38:21);}
        else if(b.flight>24)b.slow=13;
        b.spin=0;
      }
    }else if(cmd&STROKE&&!b.stroke)b.stroke=12;
    if(edge&POWER&&b.gift){
      if(b.gift===1)b.jet=max(b.jet,60);
      if(b.gift===2){b.shield=120;b.slow=0;}
      if(b.gift===3){
        const target=this.boats.filter(a=>!a.finish&&a.s>b.s).sort((a,c)=>a.s-c.s)[0];
        if(target&&!target.shield){target.slow=26;target.splash=16;}
        else b.jet=max(b.jet,34);
      }
      b.gift=0;
    }
    const steer=Number(!!(cmd&2))-(cmd&1);
    const flow=b.next>2?floor(this.value(b.next)/151)%11-5:0;
    b.dx+=clamp(steer*(b.air?24:38)+flow-b.dx,-7,7);
    b.x=clamp(b.x+b.dx,-636,636);
    const region=floor(b.s/30000)%6;
    if(region===4&&this.kind(b.next)==='whirl'&&b.next*2500-b.s<1800)
      b.dx=clamp(b.dx+Math.sign(this.lane(b.next)-b.x)*5,-43,43);
    let pace=72+min(54,floor(b.s/30000)*(this.mode===1?3:1));
    if(b.stroke>3)pace+=19;
    if(b.jet)pace+=38;
    if(b.slow)pace-=37;
    if(cmd&BRACE&&!b.air&&!b.splash)pace-=22;
    if(b.branch<0)pace-=6;
    if(b.branch>0)pace+=this.cave?11:6;
    if(bot)pace+=b.slot*3-4;
    b.v+=clamp(max(32,pace)-b.v,-7,6);
    b.s+=b.v;
    const n=b.next,type=this.kind(n),delta=n*2500-b.s;
    if(edge&THROW&&!b.cast&&b.castTarget!==n){
      b.cast=10;
      b.castTarget=0;
      if((type==='save'||type==='drop'&&b.branch<0)&&delta>=-90&&delta<=1400&&abs(b.x-(type==='drop'?0:this.lane(n)))<=290){
        b.castTarget=n;
        b.saved++;
        const bit=1<<((this.seed%12+(floor(n/12)*3+floor(n%12/4))*5)%12);
        b.mask|=bit;
        if(n<=10)b.firstReach|=bit;
        b.jet=max(b.jet,17);
      }
    }
    const contact=type==='log'?255:type==='rock'?291:0;
    if(delta>contact)return;
    b.next++;
    const gap=abs(b.x-this.obstacle(n,this.tick));
    switch(type){
      case 'fork':b.branch=b.x< -212?-1:b.x>212?1:0;break;
      case 'drop':
        if(!b.branch){b.air=b.flight=region===3?37:31;b.spin=0;b.jet=max(b.jet,21);}
        else if(b.branch>0&&this.cave){b.gems+=3;b.jet=max(b.jet,28);}
        break;
      case 'crate':
        b.branch=0;
        if(this.mode===2)b.gift=1+floor(this.value(n+b.slot)/113)%3;
        else if(gap<235)b.shield=78;
        break;
      case 'surf':if(gap<235){b.air=b.flight=region===5?24:19;b.spin=0;b.jet=max(b.jet,18);}break;
      case 'gem':if(gap<235){b.gems++;b.jet=max(b.jet,region===2?32:18);}break;
      case 'rock':case 'log':case 'whirl':
        if(gap<(type==='log'?289:240)&&!b.air){
          b.splash=10;
          if(b.shield)b.shield=0;
          else if(b.braced&&cmd&BRACE)b.slow=8;
          else{b.slow=24;b.hits++;if(this.mode===1)b.hull--;b.dx=b.x>0?-35:35;}
        }
    }
    if(!b.hull||this.mode!==1&&b.s>=180000)b.finish=this.tick;
  }
}

const careFields=['fed','brushed','played'];
function progress(profile){
  const p=profile.wildwater||{};
  const read=(k,max)=>Number.isSafeInteger(p[k])&&p[k]>=0&&p[k]<=max?p[k]:0;
  const mask=read('mask',4095),rider=read('rider',12);
  const data={mask,day:read('day',1000000),milestones:read('milestones',3),best:read('best',1e9),
    rider:rider&&(mask&(1<<(rider-1)))?rider:0};
  for(const k of [...careFields,'crests'])data[k]=read(k,4095)&mask;
  return data;
}
export function outfit(profile,packed){
  const {mask,rider}=progress(profile);
  const found=mask.toString(2).replaceAll('0','').length;
  const levels=[[0,2,8],[0,1,5],[0,3,7],[0,1,4]];
  let kit=0;
  for(let i=0;i<4;i++){
    const part=floor(packed/(3**i))%3;
    if(found>=levels[i][part])kit+=part*(3**i);
  }
  return {kit,friend:rider?rider-1:mask?Math.log2(mask&-mask):-1};
}
function save(store,profile,data,points){
  const before=profile.wildwater,stars=profile.stars??0;
  if(!Number.isSafeInteger(stars+points))return false;
  profile.wildwater=data;
  if(!store)return true;
  profile.stars=stars+points;
  try{store.save();return true;}catch{
    try{
      const disk=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[profile.username];
      if(disk?.stars===profile.stars&&JSON.stringify(disk.wildwater)===JSON.stringify(data))return true;
    }catch{}
    if(before===undefined)delete profile.wildwater;else profile.wildwater=before;
    profile.stars=stars;return false;
  }
}
function rewards(store,profile,r,slot,day,mission){
  const p=progress(profile),b=r.boats[r.mode===2?slot:0];
  let points=0;
  // Everyone can steer and rescue. A passenger who never contributed cannot
  // farm the family's daily or milestone Stars.
  if(r.contributions[slot]>=3){
    p.mask|=b.mask;
    if(mission>=0)p.crests|=b.firstReach&(1<<mission);
    if(r.mode===1)p.best=max(p.best,floor(b.s/100));
    if(b.saved>=3&&day>p.day){points+=3;p.day=day;}
    if(!r.mode&&b.saved>=3&&!(p.milestones&1)){p.milestones|=1;points+=2;}
    if(p.mask===4095&&!(p.milestones&2)){p.milestones|=2;points+=5;}
  }
  if(!store)points=0;
  const ok=JSON.stringify(p)===JSON.stringify(progress(profile))||save(store,profile,p,points);
  return {ok,earned:ok?points:0};
}

export function createRapids({store,send,describe,present}){
  const rooms=new Set(),seated=new Map();
  let lobby=null;
  const reply=(p,data)=>send(p.ws,{type:'rapids',...data});
  const valid=p=>!!p?.profile&&(p.zone==='rapids'||(p.zone==='woods'&&p.riverValley===true))&&present(p);
  const day=()=>floor(Date.now()/86400000);
  function card(p,action='card',result={}){
    reply(p,{action,...progress(p.profile),stars:p.profile.stars??0,today:day(),cave:hasCompletedPaddleHunt(p.profile),...result});
  }
  function publish(room,action){
    const people=room.seats.map(s=>s.person);
    room.seats.forEach(({p},slot)=>reply(p,{action,slot,people,seed:room.seed,mode:room.mode,mission:room.mission,cave:room.cave,shared:room.shared}));
  }
  function leave(p){
    const room=seated.get(p);
    if(!room)return;
    seated.delete(p);
    const seat=room.seats.find(s=>s.p===p);
    seat.p=null;
    if(!room.r)room.seats=room.seats.filter(s=>s.p);
    if(!room.seats.some(s=>s.p)){
      rooms.delete(room);
      if(lobby===room)lobby=null;
    }else if(!room.r)publish(room,'lobby');
  }
  function start(room){
    room.cave=room.seats.every(s=>hasCompletedPaddleHunt(s.p.profile));
    room.r=new River(room.mode,room.seed,room.seats.length,room.cave);
    publish(room,'start');
  }
  function handle(p,m){
    if(m.action==='leave')return leave(p);
    if(!valid(p))return;
    if(m.action==='card')return card(p);
    const room=seated.get(p);
    if(!room){
      if(!Number.isInteger(m.cmd)||m.cmd<0)return;
      if(m.action==='care'){
        // Cosmetic only. Never accept a client rescue, crest or Star count.
        const data=progress(p.profile),id=m.cmd%12,task=floor(m.cmd/12);
        if(task>3||!(data.mask&(1<<id))||(task===3&&data.mask.toString(2).replaceAll('0','').length<4))
          return card(p,'card',{care:-1,ok:false});
        if(task===3)data.rider=id+1;
        else data[careFields[task]]|=1<<id;
        const ok=JSON.stringify(data)===JSON.stringify(progress(p.profile))||save(store,p.profile,data,0);
        return card(p,'card',{care:m.cmd,ok});
      }
      // A guide can select a rescue anywhere. Boarding still requires the raft.
      if(p.zone==='woods'&&!(Math.hypot(p.x-50,p.z-9.5)<=3.25))return;
      const request=m.action==='mission';
      if(!request&&!['join','solo'].includes(m.action)||m.cmd>=81*(request?12:3))return;
      const mission=request?floor(m.cmd/81):-1;
      const seed=request?randomInt(1,83333)*12+(mission-(mission%3)*5+12)%12:randomInt(1,1000000);
      const shared=m.action==='join';
      if(shared&&lobby&&(lobby.r||lobby.seats.length===4))return reply(p,{action:'busy'});
      const group=shared&&lobby||{shared,mission,mode:request?0:m.cmd%3,seed,seats:[],cave:false,paused:false};
      if(shared)lobby=group;
      rooms.add(group);seated.set(p,group);
      group.seats.push({p,person:{...describe(p),...outfit(p.profile,request?m.cmd%81:floor(m.cmd/3))},held:0,edge:0});
      if(shared)publish(group,'lobby');else start(group);
    }else if(!room.r&&room.seats[0].p===p&&m.action==='start')start(room);
    else if(room.r&&!room.shared&&m.action==='pause')room.paused=m.cmd===1;
    else if(room.r&&m.action==='drive'&&Number.isInteger(m.cmd)&&m.cmd>=0&&m.cmd<=63){
      const s=room.seats.find(s=>s.p===p);
      s.held=m.cmd;s.edge|=m.cmd&~TURN;
    }
  }
  function tick(){
    for(const room of rooms){
      for(const {p} of [...room.seats])if(p&&!valid(p))leave(p);
      if(!rooms.has(room))continue;
      if(!room.r||room.paused)continue;
      const inputs=room.seats.map(s=>{
        const cmd=s.held|s.edge;s.edge=0;
        return s.p?cmd:-1;
      });
      const r=room.r;
      r.step(inputs);
      room.seats.forEach(({p},slot)=>{
        if(!p)return;
        reply(p,{action:'step',frame:r.tick+60,inputs});
        if(r.done){
          card(p,'result',rewards(store,p.profile,r,slot,day(),room.mission));
          seated.delete(p);
        }
      });
      if(r.done){
        rooms.delete(room);
        if(lobby===room)lobby=null;
      }
    }
  }
  return {handle,tick,leave};
}
