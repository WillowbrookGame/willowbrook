import assert from 'node:assert/strict';
import {createMailDash,runner,advance,move,pattern} from './mail_dash.mjs';

// Keep the host aligned with the client at every speed, including a
// terminal step packet that ends between row crossings.
function approach(block,period=75) {
 const r=runner(1);
 r.row=4;r.period=period;r.rescue=false;r.upcoming=pattern(1,5);
 r.upcoming.blocks[1]=block;
 return r;
}
for(const kind of ['cart','van']){
 for(let period=42;period<=75;period+=3){
  const r=approach(kind,period);
  const first=period-Math.floor(2.26*period/(12*(kind==='cart'?1.38:1)));
  for(let t=1;t<first;t++)advance(r);
  assert.equal(r.hits,0);
  advance(r);
  assert.ok(r.crashed&&r.hits===1&&r.row===4&&r.sub===first,kind+' contact at '+period);
 }
}
const early=approach('van');
early.sub=57;move(early,'l');
for(let i=0;i<18;i++)advance(early);
assert.ok(!early.hits&&early.row===5);
const late=approach('van');
late.sub=60;move(late,'l');advance(late);
assert.ok(late.crashed);
const side=approach('van');
side.lane=0;side.sub=62;move(side,'r');
for(let i=0;i<4;i++)advance(side);
assert.ok(side.crashed);
for(const onRamp of [false,true]){
 const r=approach('roof');
 if(onRamp)r.roof=1;
 for(let i=0;i<75;i++)advance(r);
 assert.equal(r.crashed,!onRamp);
}
for(const protection of ['board','rescue','shield','boots','jetpack','rocket','express']){
 const r=approach('van');
 if(protection==='board')move(r,'b');
 if(protection==='rescue')r.rescue=true;
 if(protection==='shield')r.shield=64;
 if(protection==='express')r.express=64;
 if(protection==='boots'){r.power=1;r.boost=90;r.sub=45;move(r,'u');}
 if(protection==='jetpack'||protection==='rocket'){r.power=protection==='jetpack'?2:4;r.boost=90;}
 while(!r.crashed&&r.row===4)advance(r);
 assert.ok(!r.crashed&&r.row===5,protection);
 assert.equal(r.hits,['board','rescue'].includes(protection)?1:0,protection);
}

// A clean alternate route must match the Godot fixture exactly.
function challenge(choose){
 const r=runner(2);
 while(r.row<850&&!r.crashed){
  const q=r.upcoming;
  const target=choose(q,r)?q.alt:q.lane;
  if(r.sub>=2&&!r.shift&&r.lane!==target)move(r,r.lane<target?'r':'l');
  if(r.period-r.sub===20&&!r.balloon){
   if(q.blocks[r.lane]==='hop')move(r,'u');
   if(q.blocks[r.lane]==='duck')move(r,'d');
  }
  advance(r);
 }
 assert.equal(r.drops,53);
 assert.equal(r.hits,0);
 return r;
}
const gold=challenge(q=>q.alt>=0);
assert.deepEqual([gold.goldDeliveries,gold.bonus,gold.letters],[13,858210,2354]);
const missed=challenge((q,r)=>q.alt>=0&&r.row%16!==11);
assert.equal(missed.goldDeliveries,0,'two seals still deliver, without a bonus');
const normal=challenge(()=>false);
assert.equal(normal.goldDeliveries,0);
assert.ok(gold.bonus>normal.bonus);
for(let course=1;course<=200;course++){
 for(let i=1;i<60;i+=4){
  const offers=Array.from({length:4},(_,j)=>pattern(course,(i+j)*16+10));
  assert.equal(offers.filter(row=>row.golden).length,1);
 }
}

let now=Date.UTC(2026,11,26),writes=0;
const profiles={};
function player(username){
 const profile={username,stars:0};
 profiles[username]=profile;
 return {profile,zone:'private',updated:now};
}
const store={state:{profiles},save(){writes++;}};
const game=createMailDash(store);
const sam=player('sam'),lee=player('lee');
const handle=(p,m)=>game.handle(p,m,now);
const begin=(p,mode='solo')=>handle(p,{action:'begin',mode});
const first=begin(sam);
const edge={action:'step',id:first.id,from:0,to:60,keys:[]};
assert.equal(handle(sam,edge).ok,false,'future input');
now+=1000;
assert.equal(handle(lee,edge).ok,false,'wrong player');
assert.equal(handle(sam,{...edge,keys:[[9,'u'],[3,'l']]}).ok,false);
assert.equal(handle(sam,{...edge,keys:[[0,'x']]}).ok,false);
assert.equal(handle(sam,{...edge,keys:[[60,'u']]}).ok,false);
assert.equal(handle(sam,{...edge,stars:10000,drops:12,earned:25}),null);
assert.equal(handle(sam,edge).ok,false,'duplicate tick range');
assert.equal(handle(sam,{...edge,from:60,to:181}).ok,false);
assert.equal(sam.profile.stars,0);
sam.zone='town';
assert.equal(handle(sam,edge),null);
sam.zone='private';
now+=15000;
assert.equal(handle(sam,{...edge,from:60,to:180}),null);
assert.equal(handle(sam,{...edge,from:180,to:300}).earned,0,'stationary player gets no Stars');
assert.equal(sam.profile.stars,0);

function drive(p,start,target,{broken=false,metres=Infinity,takeGold=false}={}){
 now+=start.delay;
 const r=runner(start.course);
 let from=0,keys=[],last,earned=0;
 while(!r.crashed&&r.row<target){
  function press(key){move(r,key);keys.push([r.tick,key]);}
  if(r.sub===3||r.sub===12){
   const q=r.upcoming,goal=takeGold&&q.feature==='seal'?q.alt:q.lane;
   if(r.lane!==goal)press(r.lane<goal?'r':'l');
  }
  if(r.sub===r.period-20){
   const b=r.upcoming.blocks[r.lane];
   if(b==='hop')press('u');
   if(b==='duck')press('d');
  }
  advance(r);
  const finish=r.row===target||r.row*12+Math.floor(r.sub*12/r.period)>=metres;
  if(r.tick-from===30||finish){
   now+=Math.ceil((r.tick-from)*1000/60);
   const packet={action:'step',id:start.id,from,to:r.tick,keys,end:finish};
   const answer=handle(p,packet);
   if(broken&&answer?.ok===false)return;
   if(answer){
    assert.equal(answer.ok,true,JSON.stringify(packet));
    assert.equal(answer.total>=r.drops,true);
    earned+=answer.earned;
   }
   from=r.tick;keys=[];last=packet;
   if(finish)break;
  }
 }
 assert.equal(r.hits,0);
 assert.equal(r.drops,Math.floor((r.row+2)/16));
 assert.equal(handle(p,last).ok,false,'no replay on finish');
 return earned;
}
assert.equal(drive(sam,begin(sam),14),3);
assert.equal(drive(sam,begin(sam),14),0,'retry');
assert.equal(drive(sam,begin(sam,'race'),96),27,'remaining daily 22 + first kilometre');
assert.equal(sam.profile.mailDash.daily,15);
assert.equal(drive(sam,begin(sam,'team'),96,{takeGold:true}),0,'gold never bypasses the shared daily card');
const g=begin(lee,'ghost');
assert.equal(g.name,'sam');
assert.equal(g.ghost.length,96);
assert.equal(drive(lee,g,96),30,'independent accounts');
const again={...sam};
game.leave(sam);
assert.equal(drive(again,begin(again),96),0,'new session');
now+=86400000;
assert.equal(drive(again,begin(again),96),25,'new server day');
assert.equal(drive(again,begin(again),850),65,'5k, 10k, clean ten, all districts');
assert.equal(drive(again,begin(again),850),50,'100 lifetime');
assert.equal(drive(again,begin(again),850),0);
assert.equal(sam.profile.stars,170);
const family=player('family'),friend=player('friend');
const race=begin(family,'race');
now+=2000;
const other=begin(friend,'race');
assert.equal(race.delay,other.delay+2000);
assert.equal(other.racers,2);
assert.equal(race.course,other.course);
assert.equal(handle(friend,{action:'step',from:0,to:20,id:other.id,keys:[]}).ok,false);
game.leave(friend);
game.leave(family);
const a=begin(family,'team'),b=begin(friend,'team');
assert.equal(b.racers,2);
assert.equal(drive(family,a,16),3);
const status=handle(friend,{action:'step',from:0,to:20,id:b.id,keys:[]});
assert.equal(status.team,1);
game.leave(friend);
const crashPlayer=player('contact');
const crashTicket=begin(crashPlayer);
for(let from=0;from<361;from+=90){
 const to=Math.min(361,from+90);
 now+=1500;
 // Spend the balloon on the first barrier and duck the second.
 const keys=from===270?[[277,'d']]:[];
 const result=handle(crashPlayer,{action:'step',id:crashTicket.id,from,to,keys,end:to===361});
 if(to===361){
  assert.equal(result.best,57);
  assert.equal(result.earned,0);
 }
}
const paused=player('paused');
const ticket=begin(paused);
now+=1100;
handle(paused,{action:'step',id:ticket.id,from:0,to:60,keys:[]});
const quit=handle(paused,{action:'quit',id:ticket.id});
assert.equal(quit.best,9);
assert.equal(quit.letters,0,'idle letters stay unbanked');
assert.equal(quit.earned,0);
assert.equal(handle(paused,{action:'quit',id:ticket.id}).ok,false);
// After losing a letter, sending first must not put the trailing runner
// ahead just because the other player's next half-second isn't here yet.
{
 const trail=player('trail'),lead=player('lead');
 const a=begin(trail,'race'),b=begin(lead,'race');
 now+=a.delay;
 for(let from=0;from<120;from+=30){
  now+=500;
  const packet={action:'step',from,to:from+30,keys:[]};
  const slow=handle(trail,{...packet,id:a.id,keys:from?[]:[[0,'r'],[20,'l']]});
  const fast=handle(lead,{...packet,id:b.id});
  if(from>0)assert.equal(slow.rank,2);
  assert.equal(fast.rank,1);
 }
 game.leave(trail);game.leave(lead);
}
// Server rank, a missed third gate and dissimilar packet boundaries.
function finishRace(first,second){
 const a=begin(first,'race'),b=begin(second,'race');
 now+=a.delay;
 const r=runner(a.course);
 let keys=[],from=0,reply;
 while(r.row<46){
  const target=r.row===41?(r.upcoming.lane+1)%3:r.upcoming.lane;
  function press(k){keys.push([r.tick,k]);move(r,k);}
  if(r.sub>=3&&!r.shift&&r.lane!==target)press(r.lane<target?'r':'l');
  if(r.period-r.sub===20){
   const hazard=r.upcoming.blocks[r.lane];
   if(hazard==='hop')press('u');
   if(hazard==='duck')press('d');
  }
  advance(r);
  if(r.tick-from<30&&r.row<46)continue;
  now+=500;
  const packet={action:'step',from,to:r.tick,keys};
  const score=handle(first,{...packet,id:a.id});
  assert.ok(score.ok);
  if(r.row===46){
   assert.equal(r.drops,2);
   now+=500;
   // Collect a letter beyond the finish. It can't decide the race.
   packet.to+=25;
   if(r.lane!==r.upcoming.lane)keys.push([r.tick,r.lane<r.upcoming.lane?'r':'l']);
  }
  reply=handle(second,{...packet,id:b.id});
  assert.ok(reply.ok);
  from=r.tick;keys=[];
 }
 assert.equal(reply.tied,true);
 assert.equal(reply.winner,'');
 assert.equal(reply.rank,1);
 game.leave(first);game.leave(second);
}
finishRace(player('one'),player('two'));
for(let i=0;i<7;i++){
 const ticket=begin(sam);
 const before=sam.profile.mailDash.letters;
 for(let from=0;from<300;from+=100){
  now+=1700;
  handle(sam,{action:'step',id:ticket.id,from,to:from+100,keys:[]});
 }
 assert.equal(sam.profile.mailDash.letters,before);
}
const fail=player('failure');
const persist=store.save;
store.save=()=>{throw Error('unavailable');};
drive(fail,begin(fail),16,{broken:true});
assert.equal(fail.profile.stars,0);
assert.equal(fail.profile.mailDash,undefined);
store.save=persist;
assert.equal(drive(fail,begin(fail),16),3);
const milestones=player('kilometres');
for(const [metres,flag] of [[1000,1],[5000,2],[10000,4]]){
 for(const at of [metres-1,metres,metres+1]){
  drive(milestones,begin(milestones),900,{metres:at});
  assert.equal(milestones.profile.mailDash.best,at);
  assert.equal(!!(milestones.profile.mailDash.once&flag),at>=metres);
 }
}
for(let c=1;c<50;c++){
 for(let n=1;n<=1050;n++){
  const q=pattern(c,n);
  assert.ok(!['cart','van'].includes(q.blocks[q.lane]));
  if(n%16===14)assert.notEqual(q.lane,pattern(c,n-4).lane);
 }
}
console.log('PASS Dash truck contact, replay, timing, duplicate rejection, save rollback, daily cap, all lifetime badges, ghost, 51,450 rows.',writes,'writes');
