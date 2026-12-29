// Optional local Web preview. Travel uses the admitted /play peer, never a
// second login, browser ticket, or a client-supplied profile or player ID.
import {Crossing} from './voyage_cross.mjs';
import {loadSea} from './helm_world.mjs';

const allowed=new Set(['strip','ready','board','ride','invite','swap','take','tow','cancel','dock',
  'fly','guideRide','airRide','launch','touchdown','rescue','home','walk','input','stay']);
const idle=(w,q)=>!q.boat && !w.seat(q);
const near=(p,x,z)=>p.grounded && !p.vehicleSeat && Math.abs(p.y)<2 && Math.hypot(p.x-x,p.z-z)<=4;

export function islandTravel(stage){
  return ({accounts,pets,character,admitted,send,fishing,rally})=>{
    const w=new Crossing(loadSea(stage,true));
    const active=new Map(), keys=new Map();
    // Use the ordinary atomic account save. The safe port is a server-only
    // field. Seats and moving vehicles are deliberately process-local.
    function checkpoint(q){
      const profile=accounts.state.profiles[q.username];
      if(!profile || profile.id!==q.account)return;
      const loc=q.port==='home'?(q.field?'field':'pier'):q.port;
      const prior=profile.islandPort;
      if(prior===loc || w.tick<(q.retryTick??0))return;
      try{
        profile.islandPort=loc;
        accounts.save();
      }catch{
        if(prior===undefined)delete profile.islandPort;
        else profile.islandPort=prior;
        q.retryTick=w.tick+120;
        w.message(q,'Port save pending. Reconnect at the previous landing.');
      }
    }
    function recovery(p){
      const id=p.profile.id;
      const q=w.players.get(keys.get(id));
      if(q && (!idle(w,q)||q.port!=='home'))return true;
      const port=p.profile.islandPort;
      return port==='snow'||w.sea.ports.has(port);
    }
    function leave(p){
      const q=active.get(p);
      if(!q)return;
      checkpoint(q);
      active.delete(p);
      rally.leave(p);
      w.leave(q);
    }
    function reply(p,extra){send(p.ws,{type:'islandTravel',...extra});}
    function open(p,resume){
      if(active.has(p))return;
      const id=p.profile.id;
      const field=p.zone==='airfield' && near(p,4,30);
      const pier=p.zone==='beach' && near(p,37.5,-8.5) && !fishing.visual(p).cast;
      const away=recovery(p);
      if(p.vehicleSeat || (!away && (!field && !pier || resume)))
        return reply(p,{status:'denied'});
      const q=w.join(keys.get(id));
      if(!q)return reply(p,{status:'denied'});
      keys.set(id,q.key);
      q.account=id;
      q.username=p.profile.username;
      byId.set(q.id,q);
      q.avatar=character(p.profile);
      // Replace all sandbox defaults before the first command or view.
      const pet=pets.companion(p.profile);
      const own=pet?pets.snapshot(p.profile).pets:{activeId:null,owned:[]};
      q.profile={airMail:p.profile.airMail??0,pets:own,activitySaves:{}};
      q.pet=pet??'';
      if(away && idle(w,q) && q.port==='home'){
        q.port=p.profile.islandPort;q.field=false;q.foot=w.spawn(q);
      }
      if(!away)q.field=field;
      fishing.close(p);
      active.set(p,q);
      p.zone='private';
      checkpoint(q);
      publish(p,q);
    }
    function publish(p,q){
      if(!admitted(p)){leave(p);return;}
      checkpoint(q);
      const here=q.port==='snow' && idle(w,q);
      if(p.zone==='snowbell' && !here)rally.leave(p);
      p.zone=here?'snowbell':'private';
      if(here)Object.assign(p,q.foot,{grounded:true,updated:Date.now()});
      const state=w.view(q);
      // Only the current player's companion goes to the walker. The garage
      // and all progress use the normal account activity protocol.
      state.garage={};
      state.pets={activeId:q.profile.pets.activeId,owned:q.profile.pets.owned.filter(x=>x.id===q.profile.pets.activeId)};
      for(const row of state.riders){
        const rider=byId.get(row.id);
        row.character=rider?.avatar??'male-a';
      }
      reply(p,{status:'active',state});
    }
    const byId=new Map();
    function handle(p,m){
      if(m.op==='open'||m.op==='resume'){
        open(p,m.op==='resume');
        return;
      }
      const q=active.get(p);
      if(!q)return;
      if(m.op==='exit'){
        if(q.port!=='home'||!idle(w,q))return;
        const terminal=q.field?'airfield':'beach';
        leave(p);
        reply(p,{status:'exit',terminal});
        return;
      }
      if(!allowed.has(m.op))return;
      if(['strip','ready'].includes(m.op) && typeof m.port!=='string')return;
      if(m.op==='input' && ![m.turn??0,m.steer??0,m.throttle??0,m.climb??0].every(n=>Number.isFinite(n)&&Math.abs(n)<=1))return;
      w.command(q,m);
    }
    let prev=performance.now(),acc=0;
    const timer=setInterval(()=>{
      const now=performance.now();
      acc+=Math.min(150,now-prev);prev=now;
      if(!active.size && !w.boats.size && !w.air.pilot){acc=0;return;}
      while(acc>=1000/60){w.advance();acc-=1000/60;}
      for(const [p,q] of active)publish(p,q);
    },40);
    return {handle,leave,recovery,active:p=>active.has(p),close(){clearInterval(timer);for(const p of active.keys())leave(p);}};
  };
}
