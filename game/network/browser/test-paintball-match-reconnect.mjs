import assert from 'node:assert/strict';
import {createPrivatePaintballMatches} from './paintball_matches_preview.mjs';

async function fixture() {
 let clock=1_000;
 let finishResume;
 const sent=[], calls=[], hidden=[];
 const player=id=>({profile:{id,username:'qa_'+id}});
 const first=player(1), second=player(2);
 const resumed=player(1);
 const matches=createPrivatePaintballMatches({
  worker:{
   healthy:()=>true,
   call:async(action,args)=>{
    calls.push({action,...args});
    if(action==='resume')return await new Promise(resolve=>{finishResume=resolve;});
    return {ok:true};
   }
  },
  now:()=>clock, admitted:p=>Boolean(p?.profile),
  send:(p,m)=>sent.push({p,m}), hideFromWorld:p=>hidden.push(p)
 });
 const lobby={revision:1,slots:[
  {id:'1',account:1,alias:'A',peer:first},{id:'2',account:2,alias:'B',peer:second}
 ]};
 assert.deepEqual(await matches.start(lobby,lobby.slots[0],1),{ok:true});
 const enter=sent.find(({p,m})=>p===first&&m.action==='enter').m;
 const view=p=>matches.handle(p,{type:'paintballMatch',action:'view',epoch:enter.epoch},clock);
 return {matches,first,second,resumed,enter,sent,calls,hidden,view,
  at:t=>{clock=t;return t;},allowResume:()=>finishResume({ok:true})};
}

{
 const f=await fixture();
 const {matches,first,second,resumed}=f;
 assert.equal(f.enter.eventDeltas,true);
 await f.view(first);
 assert.equal(Object.hasOwn(f.calls.at(-1),'afterEvent'),false,'Legacy view gets complete history');
 const request={type:'paintballMatch',action:'view',epoch:f.enter.epoch};
 await matches.handle(first,{...request,afterEvent:13},1100);
 assert.equal(f.calls.at(-1).afterEvent,13);
 const count=f.calls.length;
 for(const afterEvent of [-1,1.1,{},null,2**32])await matches.handle(first,{...request,afterEvent},1200);
 assert.equal(f.calls.length,count);
 assert.equal(matches.disconnect(first,f.at(2_000)),true);
 // A session returns near the end of the hold, long after the old idle timer.
 f.at(21_000);
 await f.view(second);
 matches.tick(21_000);
 const resume=matches.resume(resumed,21_000);
 f.at(21_900);
 f.allowResume();
 assert.equal(await resume,true);
 assert.equal(matches.active(first),false);
 assert.equal(matches.active(resumed),true);
 assert.equal(f.hidden.at(-1),resumed);
 await matches.handle(resumed,{...request,afterEvent:13},21900);
 assert.equal(f.calls.at(-1).afterEvent,13);
 const reentry=f.sent.find(({p,m})=>p===resumed&&m.action==='enter').m;
 assert.equal(reentry.epoch,f.enter.epoch);
 assert.equal(reentry.selfSlot,f.enter.selfSlot);
 // The scheduler can tick before the browser sends its first packet back.
 matches.tick(f.at(21_901));
 assert.equal(matches.active(resumed),true,'Reconnect must not inherit the old idle deadline');
 assert.equal(f.calls.filter(x=>x.action==='leave').length,0);
 // Measure the new idle window from completed reattachment, not its request.
 f.at(36_899);
 await f.view(second);
 matches.tick(36_899);
 assert.equal(matches.active(resumed),true,'The resumed slot gets a full idle window');
 matches.tick(f.at(36_901));
 assert.equal(matches.active(resumed),false,'Normal idle removal still applies');
 assert.equal(matches.active(second),true);
 assert.ok(f.sent.some(({p,m})=>p===resumed&&m.action==='ended'&&m.returnTown));
}

{
 const f=await fixture();
 assert.equal(f.matches.disconnect(f.first,f.at(2_000)),true);
 f.at(22_000);
 await f.view(f.second);
 assert.equal(await f.matches.resume(f.resumed,22_000),false,'Expired hold must not allow re-entry');
 f.matches.tick(22_000);
 assert.equal(f.matches.active(f.resumed),false);
 assert.equal(f.matches.active(f.second),true);
 assert.equal(f.calls.filter(x=>x.action==='resume').length,0);
 assert.ok(f.calls.some(x=>x.action==='leave'&&x.slot===f.enter.selfSlot));
}

console.log('PASS Paintball reconnect: same slot and match, fresh idle window, ordinary inactivity and hold expiry still enforced.');
