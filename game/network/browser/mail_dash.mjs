// Host replay of game/mail_dash/route.gd. Only input edges cross the wire.
// A packet acknowledges a contiguous range of at most two seconds of ticks.
import {randomInt} from 'node:crypto';
import {readFileSync} from 'node:fs';

function mix(value){
 return ((value*48271)%2147483647*48271)%2147483647;
}
export function pattern(course,n) {
 const slot=n%16,lap=Math.floor(n/16),area=Math.floor(lap/2)%8;
 const h=mix(course+n*719+lap*113);
 const plan=mix(course+lap*2389+(lap%13)*course%971);
 const side=2*(Math.floor(plan/37)%2);
 const address=plan%3,gate=(address+1+Math.floor(plan/83)%2)%3;
 let path=Math.floor(h/101)%3,item='',feature='',alt=-1;
 const blocks=['','',''];
 const golden=lap>0&&(lap-1)%4===mix(course+Math.floor((lap-1)/4)*4891)%4;
 let power=lap===0?0:lap===1?1:Math.floor(plan/727)%5;
 if(golden&&power===2)power=3;
 if(slot===6){item='power';if(lap===0)path=1;}
 else if(slot===10){item='parcel';path=address;}
 else if(slot===14){item='gate';path=gate;}
 else if(slot===7||slot===8){
  path=Math.floor(plan/251)%3;
  blocks[path]=slot===7?'ramp':'roof';
 }else if(n<=5){
  path=1;
  if(n===2)blocks.fill('hop');
  if(n===4)blocks.fill('duck');
  if(n===5){blocks[1]='van';path=0;}
 }else if(golden&&slot>=11&&slot<=13){
  feature='seal';path=side;alt=slot===12?2-side:1;
  blocks[alt]=slot===12?'duck':'hop';
 }else if(slot>=1&&slot<=5){
  switch(area){
   case 0:
    if(slot===2){feature='garage';blocks.fill('van');blocks[path]='';}
    if(slot===4){feature='traffic';blocks[side]='van';path=2-side;}
    break;
   case 1:
    feature='harvest';path=[side,1,2-side,1,side][slot-1];
    blocks[(path+1)%3]='van';blocks[(path+2)%3]='hop';
    if(slot===2||slot===4)blocks[path]='hop';
    break;
   case 2:
    feature='woods';path=side;alt=slot%2?1:2-side;
    blocks[alt]=slot%2?'hop':'duck';
    if(slot===2||slot===4)blocks[path]=slot===2?'duck':'hop';
    break;
   case 3:
    if(slot===2||slot===3){
     feature='pier';path=side;alt=1;
     blocks[alt]=slot===2?'ramp':'roof';blocks[2-side]='van';
    }
    if(slot===4)blocks.fill('hop');
    break;
   case 4:
    feature='runway';blocks[(path+1)%3]='cart';blocks[(path+2)%3]='hop';
    if(slot===2||slot===5)blocks[path]='hop';
    break;
   case 5:
    feature='ice';blocks[(path+1)%3]='cart';
    if(slot===2||slot===3)blocks[path]='duck';
    break;
   case 6:
    path=side;alt=slot%2?1:2-side;feature=slot===1?'lift':'sky';
    if(slot===2||slot===4)blocks.fill('hop');
    if(slot===3)blocks.fill('duck');
    break;
   case 7:
    feature='orbit';blocks[(path+2)%3]='cart';
    if(slot%2)blocks[path]='hop';
    break;
  }
 }else if(slot===12||(lap>1&&[0,9,11,15].includes(slot)&&!(area===7&&slot===0))){
  const kind=h%2===0?'hop':'duck';
  if(h%5===0)blocks.fill(kind);
  else{
   blocks[(path+1)%3]=h%4?'van':'cart';
   blocks[(path+2)%3]=h%3?kind:'van';
   if(lap>2&&h%4===1)blocks[path]=kind==='hop'?'duck':'hop';
  }
 }
 return {blocks,item,lane:path,power,golden,alt,feature};
}

export function runner(course) {
 return {course,tick:0,row:0,sub:0,period:75,lane:1,shift:0,fromLane:1,cleared:0,above:0,active:false,buffer:0,jump:0,arc:40,slide:0,balloon:0,seals:0,goldDeliveries:0,board:0,
  charges:1,shield:0,power:-1,boost:0,express:0,roof:-1,parcel:false,drops:0,
  chain:0,clean:0,letters:0,bonus:0,rescue:true,crashed:false,hits:0,upcoming:pattern(course,1)};
}
export function move(r,c) {
 if(r.crashed)return;
 if((c==='l'||c==='r')&&!r.shift){r.fromLane=r.lane;r.lane=Math.max(0,Math.min(2,r.lane+(c==='l'?-1:1)));r.shift=7;}
 if(c==='u'&&r.jump<=(r.arc===48?14:8)){if(r.jump)r.buffer=1;else{r.arc=Math.floor(r.row/32)%8===7?48:40;r.jump=r.arc;r.slide=0;}}
 if(c==='d'){r.buffer=0;r.jump=0;r.slide=r.upcoming.feature==='ice'?88:40;}
 if(c==='b'&&r.charges&&!r.board){r.charges--;r.board=600;}
}
function hit(r) {
 if(r.balloon||r.shield||r.express||(r.boost&&[2,4].includes(r.power)))return;
 r.hits++;r.seals=0;r.clean=0;r.chain=0;
 if(r.board)r.board=0;
 else if(r.rescue)r.rescue=false;
 else r.crashed=true;
 r.shield=90;
}
// Same seven-tick lane crossing and centimetre bounds as Route._vehicles.
// The front of a moving cart closes at 138% of the street speed.
function vehicles(r,column) {
 if(r.roof!==column)r.roof=-1;
 const block=r.upcoming.blocks[column];
 if(!['van','cart','roof'].includes(block)||(r.cleared&(1<<column)))return;
 if(block==='roof'&&r.roof===column)return;
 if(r.above&(1<<column))return;
 const speed=block==='cart'?138:100;
 const reach=(block==='roof'?485+621:194)+(r.board?62:32);
 if((r.period-r.sub)*1200*speed>reach*r.period*100)return;
 if(r.balloon||(r.boost&&(r.power===2||(r.power===1&&r.jump*10>=r.arc*3&&r.jump*10<=r.arc*7)))){r.above|=1<<column;return;}
 hit(r);
 if(!r.crashed)r.cleared|=1<<column;
}
export function advance(r) {
 if(r.crashed)return;
 r.tick++;r.sub++;
 for(const k of ['shift','jump','slide','balloon','boost','express','board','shield'])if(r[k])r[k]--;
 if(!r.jump&&r.buffer){r.arc=Math.floor(r.row/32)%8===7?48:40;r.jump=r.arc;r.buffer=0;}
 const u=r.upcoming,column=r.shift>3?r.fromLane:r.lane;
 if([r.period>>2,r.period>>1,(r.period*3)>>2].includes(r.sub)&&
   (column===u.lane||(r.boost&&[0,2,4].includes(r.power))||r.express)){
  r.letters++;r.bonus+=10*(r.power===3&&r.boost?2:1)*(1+Math.min(4,r.chain));
 }
 vehicles(r,column);
 if(r.crashed||r.sub<r.period)return;
 const overRoof=u.blocks[column]==='roof'&&(r.above&(1<<column));
 r.cleared=r.above=0;
 r.sub=0;r.row++;r.period=Math.max(42,75-Math.floor(r.row/16)*3);
 const b=u.blocks[column];
 const clear=(b!=='hop'||r.jump>0)&&(b!=='duck'||r.slide>0);
 if(!clear)hit(r);
 else if(b==='hop'||b==='duck'||(r.row===5&&column!==1))r.active=true;
 if(column===u.alt&&!r.crashed){
  if(u.feature==='seal'&&r.parcel&&clear&&r.seals===r.row%16-11)r.seals++;
  if(u.feature==='lift')r.balloon=r.period*4+1;
  if((u.feature==='sky'&&(r.balloon||(r.boost&&r.power===2)))||
     (u.feature==='woods'&&clear)||(u.feature==='pier'&&(r.roof===column||overRoof)))r.bonus+=150;
 }
 r.roof=b==='ramp'?column:-1;
 if(u.lane===column){
  if(u.item==='power'){r.power=u.power;r.boost=360;}
  if(u.item==='parcel'){r.parcel=true;r.seals=0;}
  if(u.item==='gate'&&r.parcel){
   r.drops++;r.chain++;r.clean++;r.bonus+=500*r.chain;r.charges=Math.min(2,r.charges+1);
   if(r.chain%5===0)r.express=480;
   if(u.golden&&r.seals===3){r.goldDeliveries++;r.letters+=12;r.bonus+=1000;}
  }
 }
 if(u.item==='gate'){
  if(!r.parcel||u.lane!==column){r.chain=0;r.clean=0;}
  r.parcel=false;r.seals=0;
 }
 r.upcoming=pattern(r.course,r.row+1);
}

const dayAt=now=>Math.floor(now/86400000);
const amounts=[3,5,7,10,5,10,20,15,20,50];
const defaults={day:-1,daily:0,once:0,total:0,letters:0,best:0,score:0,weekly:0,week:-1,trail:''};
function card(p,now){
 const data={...defaults,...p.mailDash};
 const day=dayAt(now),week=Math.floor((day+3)/7);
 if(day>data.day)Object.assign(data,{day,daily:0});
 if(week>data.week)Object.assign(data,{week,weekly:0,trail:''});
 return data;
}
function save(store,p,data,earned){
 const previous=p.mailDash,stars=p.stars;
 if(!Number.isSafeInteger(stars+earned))return false;
 p.mailDash=data;p.stars+=earned;
 try{store.save();return true;}
 catch{
  // A backup write can fail after the primary file was committed.
  try{
   const disk=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[p.username];
   if(disk?.stars===p.stars&&JSON.stringify(disk.mailDash)===JSON.stringify(data))return true;
  }catch{}
  if(previous===undefined)delete p.mailDash;else p.mailDash=previous;
  p.stars=stars;return false;
 }
}
// Three rotating skills, all require actual deliveries. The last slot is
// always the six-drop challenge. Clean streaks reset on rescue or missed gates.
function distance(r){return r.row*12+Math.floor(r.sub*12/r.period);}
export function claims(d,r,sameDay=true){
 const metres=distance(r);
 const skills=[r.drops>=2,r.clean>=2,r.drops>=2&&r.letters>=32];
 const eligible=[r.drops>=1,skills[d.day%3],r.drops>=4,r.drops>=6,
  metres>=1000,metres>=5000,metres>=10000,r.clean>=10,r.row>=224,d.total>=100];
 let earned=0;
 eligible.forEach((ok,i)=>{
  const key=i<4?'daily':'once',bit=1<<(i<4?i:i-4);
  if(ok&&(i>=4||sameDay)&&!(d[key]&bit)){d[key]|=bit;earned+=amounts[i];}
 });
 return earned;
}
export function createMailDash(store){
 const active=new WeakMap();
 const live=new Set();
 // Races share a start clock and end after three gates. Teams can join
 // in progress. An outing disappears when its last runner leaves.
 function groupFor(mode,week,now){
  if(mode!=='race'&&mode!=='team')return null;
  for(const peer of live){
   const group=peer.group;
   if(peer.mode!==mode||peer.week!==week||!group||group.players.size>=4)continue;
   if(mode==='race'&&group.start<=now+1000)continue;
   return group;
  }
  return {start:now+(mode==='race'?8000:0),players:new Map(),total:0};
 }
 function standings(run,now){
  const group=run.group;
  if(!group)return {};
  const race=run.mode==='race';
  const roster=[...group.players.values()];
  const team=group.total;
  const result=race&&(now>group.start+65000||roster.every(x=>x.final));
  if(!race)return {team,racers:roster.length};
  const mine=group.players.get(run.owner.profile);
  // Compare at a common quarter-second mark. An update arriving one
  // packet earlier must not put both racers in first. A stopped player
  // cannot hold the standings back by more than two seconds.
  const last=Math.max(...roster.map(x=>x.samples.length-1));
  const through=Math.min(...roster.filter(x=>!x.final).map(x=>x.samples.length-1));
  const mark=Math.max(last-8,through);
  const points=x=>result||mark>=x.samples.length?x.points:x.samples[mark];
  const rank=1+roster.filter(x=>points(x)>points(mine)).length;
  const best=Math.max(...roster.map(x=>x.points));
  const leaders=roster.filter(x=>x.points===best);
  const tied=result&&leaders.length>1;
  const winner=result&&!tied?leaders[0].name:'';
  return {team,winner,tied,rank,racers:roster.length};
 }
 function leave(p){
  const run=active.get(p.profile);
  if(run?.owner===p){
   const group=run.group;
   if(group){
    if(run.mode==='team'||run.r.tick===0)group.players.delete(p.profile);
    else group.players.get(p.profile).final=true;
   }
   live.delete(run);active.delete(p.profile);
  }
 }
 function handle(p,m,now){
  const profile=p.profile;
  if(!profile||p.zone!=='private')return null;
  const d=card(profile,now);
  const fail={ok:false,stars:profile.stars};
  function state(extra={}){
   const {trail,...stats}=d;
   return {ok:true,stars:profile.stars,...stats,...extra};
  }
  if(m.action==='card'){
   const leaders=Object.values(store.state.profiles).filter(t=>!t.disabled&&t.mailDash?.week===d.week&&t.mailDash.weekly>0)
    .sort((a,b)=>b.mailDash.weekly-a.mailDash.weekly).slice(0,3).map(t=>[t.username,t.mailDash.weekly]);
   return state({leaders});
  }
  if(m.action==='begin'){
   if(!['solo','race','ghost','team'].includes(m.mode))return fail;
   const old=active.get(profile);
   if(old&&now-old.created<400)return fail;
   if(old)leave(p);
   const course=m.mode==='solo'?randomInt(1,1000000):d.week+10007;
   const id=randomInt(1,2147483646);
   const group=groupFor(m.mode,d.week,now);
   const delay=m.mode==='race'?group.start-now:0;
   const run={id,owner:p,mode:m.mode,r:runner(course),created:now,start:now+delay,group,savedRow:0,trail:'',week:d.week,day:d.day};
   if(group)group.players.set(profile,{name:profile.username,points:0,samples:[0],final:false});
   active.set(profile,run);live.add(run);
   let best=0,name='',ghost='';
   if(m.mode==='ghost'){
    for(const other of Object.values(store.state.profiles)){
     const stats=other.mailDash;
     if(!other.disabled&&stats?.week===d.week&&stats.weekly>best&&stats.trail){
      best=stats.weekly;ghost=stats.trail;name=other.username;
     }
    }
   }
   return state({id,course,name,ghost,delay,...standings(run,now)});
  }
  const run=active.get(profile);
  if(!run||run.owner!==p||run.id!==m.id)return fail;
  const r=run.r;
  // Pausing flushes the final input range. Leaving the pause screen then
  // has no new ticks, but the distance and letters still need to be banked.
  if(m.action==='quit'){
   if(!r.tick){leave(p);return null;}
   m={action:'step',from:r.tick,to:r.tick,keys:[],end:true};
  }
  if(m.action!=='step')return fail;
  if(!Number.isSafeInteger(m.to)||m.from!==r.tick||(m.to<=r.tick&&!(m.end===true&&m.to===r.tick&&r.tick>0))||m.to-r.tick>120||
   m.to>(now-run.start)*.06+12||!Array.isArray(m.keys)||m.keys.length>64)return fail;
  let last=r.tick;
  for(const edge of m.keys){
   if(!Array.isArray(edge)||edge.length!==2||!Number.isInteger(edge[0])||edge[0]<last||
     edge[0]>=m.to||!['l','r','u','d','b'].includes(edge[1]))return fail;
   last=edge[0];
  }
  let i=0,earned=0,changed=false;
  const before=r.drops;
  const standing=run.group?.players.get(profile);
  while(r.tick<m.to&&!r.crashed){
   while(i<m.keys.length&&m.keys[i][0]===r.tick)move(r,m.keys[i++][1]);
   const count=r.drops;
   advance(r);
   // Freeze at the actual finish tick, independent of packet boundaries.
   if(run.mode==='race'&&!standing.final&&now<=run.group.start+65000){
    standing.points=r.bonus+distance(r);
    if(r.tick%15===0)standing.samples.push(standing.points);
    standing.final=r.row>=46||r.crashed;
   }
   if(!r.sub){
    if(run.trail.length<1200)run.trail+=r.lane;
    d.total+=r.drops-count;
    // A crossing earns a receipt only after replay. Never use a client score.
    earned+=claims(d,r,run.day===d.day);
   }
  }
  if(r.tick!==m.to){leave(p);return fail;}
  // A runner can stop at a milestone in the middle of a 12 m row.
  if(r.sub)earned+=claims(d,r,run.day===d.day);
  const done=r.crashed||m.end===true;
  if(earned||before!==r.drops||done||r.row-run.savedRow>=48){
   if(r.active)d.letters+=r.letters-(run.savedLetters||0);
   const metres=distance(r);
   d.best=Math.max(d.best,metres);
   d.score=Math.max(d.score,metres+r.bonus);
   if(run.mode!=='solo'&&run.week===d.week&&metres>d.weekly){
    d.weekly=metres;d.trail=run.trail;
   }
   if(!save(store,profile,d,earned)){leave(p);return fail;}
   run.savedLetters=r.active?r.letters:0;run.savedRow=r.row;changed=true;
  }
  if(run.group){
   run.group.total+=r.drops-before;
   if(done)standing.final=true;
  }
  const others=[];
  if(['team','race'].includes(run.mode)){
   for(const peer of live){
    if(peer===run||peer.group!==run.group||peer.week!==run.week||now-peer.owner.updated>5000)continue;
    const other=peer.r;
    others.push([peer.owner.profile.username,other.row,other.lane,other.drops]);
    if(others.length===8)break;
   }
  }
  const results=standings(run,now);
  if(done)leave(p);
  return changed||others.length||run.mode==='race'||run.mode==='team'?state({earned,others,id:run.id,...results}):null;
 }
 return {handle,leave};
}
