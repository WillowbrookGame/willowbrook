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

function drive(p,start,target,{broken=false}={}){
 now+=start.delay;
 const r=runner(start.course);
 let from=0,keys=[],last,earned=0;
 while(!r.crashed&&r.row<target){
  function press(key){move(r,key);keys.push([r.tick,key]);}
  if(r.sub===3||r.sub===12){
   if(r.lane!==r.upcoming.lane)press(r.lane<r.upcoming.lane?'r':'l');
  }
  if(r.sub===r.period-20){
   const b=r.upcoming.blocks[r.lane];
   if(b==='hop')press('u');
   if(b==='duck')press('d');
  }
  advance(r);
  if(r.tick-from===30||r.row===target){
   now+=Math.ceil((r.tick-from)*1000/60);
   const packet={action:'step',id:start.id,from,to:r.tick,keys,end:r.row===target};
   const answer=handle(p,packet);
   if(broken&&answer?.ok===false)return;
   if(answer){
    assert.equal(answer.ok,true,JSON.stringify(packet));
    assert.equal(answer.total>=r.drops,true);
    earned+=answer.earned;
   }
   from=r.tick;keys=[];last=packet;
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
assert.equal(drive(sam,begin(sam,'team'),96),0,'same card across modes');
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
assert.ok(quit.letters>0);
assert.equal(quit.earned,0);
assert.equal(handle(paused,{action:'quit',id:ticket.id}).ok,false);
const fail=player('failure');
const persist=store.save;
store.save=()=>{throw Error('unavailable');};
drive(fail,begin(fail),16,{broken:true});
assert.equal(fail.profile.stars,0);
assert.equal(fail.profile.mailDash,undefined);
store.save=persist;
assert.equal(drive(fail,begin(fail),16),3);
for(let c=1;c<50;c++){
 for(let n=1;n<=1050;n++){
  const q=pattern(c,n);
  assert.ok(!['cart','van'].includes(q.blocks[q.lane]));
  if(n%16===14)assert.notEqual(q.lane,pattern(c,n-4).lane);
 }
}
console.log('PASS Dash truck contact, replay, timing, duplicate rejection, save rollback, daily cap, all lifetime badges, ghost, 51,450 rows.',writes,'writes');
