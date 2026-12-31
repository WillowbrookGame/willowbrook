// Optional local Web preview. Travel uses the admitted /play peer, never a
// second login, browser ticket, or a client-supplied profile or player ID.
import {OceanChart} from './ocean_chart.mjs';
import {OceanPickup} from './ocean_pickup.mjs';
import {exitSide, pierExit, swimWater, reefPoint, leaveSeat, available, reboard} from './ocean_entry.mjs';
import {Crossing} from './voyage_cross.mjs';
import {loadSea} from './helm_world.mjs';
import {diveStyle} from '../../game/network/browser/dive_styles.mjs';

const allowed=new Set(['strip','ready','board','ride','invite','swap','take','tow','cancel','dock',
  'fly','guideRide','airRide','launch','touchdown','rescue','home','walk','input','stay']);
const idle=(w,q)=>!q.boat && !w.seat(q);
const near=(p,x,z)=>p.grounded && !p.vehicleSeat && Math.abs(p.y)<2 && Math.hypot(p.x-x,p.z-z)<=4;

// Inverse of bake_shallows.gd's placement on the Town chart. Only the
// nearest occupied charter crosses by default. Shared views can request a
// second distinct hull, without sending the whole fleet or a player list.
export function nearestCharter(sea,boats,p,showCrew=false,exclude=0){
  if(p.zone!=='reef'||p.y < -20)return null;
  const [ox,oz,deg]=sea.chart.reef;
  const angle=deg*Math.PI/180,c=Math.cos(angle),s=Math.sin(angle);
  const tx=ox+c*p.x-s*p.z, tz=oz+s*p.x+c*p.z;
  let best=null,nearest,range=36;
  for(const crew of boats){
    if(crew.id===exclude)continue;
    if(!crew.captain?.online && !crew.rider?.online)continue;
    const b=crew.sim.boat;
    const gap=Math.hypot(b.x-tx,b.z-tz);
    if(gap>=range)continue;
    range=gap;
    nearest=crew;
    const x=b.x-ox,z=b.z-oz;
    // The helm moves along (sin yaw, cos yaw), clockwise from +Z.
    best={id:crew.id,x:Math.round((c*x+s*z)*100)/100,z:Math.round((c*z-s*x)*100)/100,
          yaw:Math.round((b.yaw+angle)*1000)/1000};
  }
  // Send only the visible outfit and seat, a little before the reveal.
  if(showCrew && nearest && range<22 && p.y>-10){
    best.seats=[nearest.captain,nearest.rider].flatMap((q,i)=>
      q?.online && q.avatar ? [{seat:i+1,character:q.avatar,...(q.suit?{suit:q.suit}:{})}] : []);
  }
  return best;
}

// Reverse of the overhead view. Use the same chart origin, not the
// middle of the Reef. The highest cavern ceiling is -11.5 m (RIBS);
// stop well above it, even when a boat is directly over a chamber.
export function nearestSwimmer(sea,active,origin,now,animated=false){
  const [ox,oz,deg]=sea.chart.reef;
  const angle=deg*Math.PI/180,c=Math.cos(angle),s=Math.sin(angle);
  let best=null,range=26;
  for(const [p,q] of active){
    if(!q.online || !q.diving || p.zone!=='reef' || now-p.updated>650 || p.y<=-8)continue;
    const x=ox+c*p.x-s*p.z,z=oz+s*p.x+c*p.z;
    const gap=Math.hypot(x-origin.x,z-origin.z);
    if(gap>=range)continue;
    range=gap;
    best={id:q.id,x:Math.round(x*100)/100,z:Math.round(z*100)/100,
      depth:Math.round(Math.max(0,-p.y)*100)/100,yaw:Math.round((p.yaw-angle)*1000)/1000,
      moving:p.moving};
    // Match the character and equipped kit already verified on deck.
    if(animated && q.avatar && q.suit){
      best.character=q.avatar;
      best.diveLook=q.suit;
    }
  }
  return best;
}

export function islandTravel(stage,{oceanEntry=false,movingJumps=false,openOcean=false,compact=false}={}){
  return ({accounts,pets,character,admitted,send,fishing,rally,progress,logDive})=>{
    const w=new Crossing(loadSea(stage,true,true,compact));
    const chart=openOcean&&oceanEntry?new OceanChart(stage,w.sea):null;
    const platform=w.sea.ports.get('reef');
    const deck=platform?.deck;
    const pane=deck && {x:platform.dock[0]+.9,z:platform.dock[1]+21};
    const onDeck=q=>deck && q.online && q.port==='reef' && idle(w,q);
    const closeTo=(q,[x,z],radius)=>Math.hypot(q.foot.x-x,q.foot.z-z)<=radius;
    function save(profile,patch){
      const old={...profile};
      Object.assign(profile,patch);
      try{accounts.save();return true;}
      catch{
        for(const key in patch){
          if(Object.hasOwn(old,key))profile[key]=old[key];
          else delete profile[key];
        }
        return false;
      }
    }
    function equip(p,q,look){
      const result=(ok,text)=>send(p.ws,{type:'progress',action:'diveStyle',operation:'equip',ok,text,...progress(p)});
      if(!onDeck(q)||q.rest||!closeTo(q,deck.locker,2.6))return result(false,'Stand by the platform lockers.');
      if(!p.profile.diveIntroduction)return result(false,'Talk to the Dive Master in the Dive Shop first.');
      const style=diveStyle(p.profile);
      if(!style||typeof look!=='string'||!diveStyle({diveStyle:{...style,look}}))
        return result(false,'Finish more dives to unlock that look.');
      if((!p.profile.platformGear || style.look!==look) &&
        !save(p.profile,{diveStyle:{...style,look},platformGear:true}))
        return result(false,'Could not save your gear. Try again.');
      q.suit=look;
      result(true,'Gear ready.');
    }
    // Keep a dry checkpoint. Surface swimming never accrues dive credit.
    function enterWater(p,q,point,afloat=false){
      const geared=!!q.suit;
      if(geared && (!p.profile.diveIntroduction||!p.profile.platformGear||q.suit!==diveStyle(p.profile)?.look))
        return reply(p,{status:'blocked'});
      if(!q.ticket)rescue.start(q);
      if(q.boat)leaveSeat(w,q);
      q.port='reef';
      q.field=false;
      q.foot={x:0,z:27,y:.36,yaw:Math.PI};
      q.ladderHelp=null;
      q.watchSwimmer=false;
      if(!geared||afloat){
        q.rest={kind:'swim',...point,tick:w.tick,moving:false};
        return publish(p,q);
      }
      q.rest=null;
      q.diving=true;
      q.diveId=q.ticket; // Pickup offers rotate independently of this dive.
      q.entry={...point,...reefPoint(w.sea,point.x,point.z)};
      reply(p,{status:'wet',entry:q.entry});
    }
    const closeSwim=(q,r)=>Math.hypot(q.rest.x,q.rest.z-29)<=r;
    function visit(q,m){
      if(m.op==='stand'){
        if(oceanEntry && q.rest?.kind==='swim'){
          if(!closeSwim(q,3))return;
          rescue.finish(q);
          q.foot={x:0,z:27,y:.36,yaw:Math.PI};
        }
        q.rest=null;
        return;
      }
      if(q.rest){
        if(q.rest.kind!=='swim'||m.op!=='paddle'||![m.x,m.z,m.yaw].every(Number.isFinite))return;
        const [x,z,rx,rz]=deck.pool, last=q.rest;
        if((chart ? !chart.allowed(m.x,m.z,last) || Math.abs(m.yaw)>Math.PI+.01 : oceanEntry ? !swimWater(m.x,m.z) || Math.abs(m.yaw)>Math.PI+.01 : Math.abs(m.x-x)>rx || Math.abs(m.z-z)>rz) || w.tick<=last.tick ||
          Math.hypot(m.x-last.x,m.z-last.z)>Math.min(2,(w.tick-last.tick)*.09+.12))return;
        q.rest={kind:'swim',x:m.x,z:m.z,yaw:m.yaw,tick:w.tick,moving:Math.hypot(m.x-last.x,m.z-last.z)>.01};
      }else if(m.op==='swim'&&closeTo(q,deck.ladder,2.35)){
        if(oceanEntry){
          if(!q.suit){rescue.start(q);q.rest={kind:'swim',x:0,z:30,yaw:0,tick:w.tick};}
          return;
        }
        const [x,z,,rz]=deck.pool;
        q.rest={kind:'swim',x,z:z-rz,yaw:0,tick:w.tick};
      }else if(m.op==='sit'&&Number.isInteger(m.seat)&&deck.benches[m.seat]&&closeTo(q,deck.benches[m.seat],2.25)){
        for(const other of active.values())if(other.rest?.seat===m.seat)return;
        q.rest={kind:'sit',seat:m.seat};
      }
    }
    const active=new Map(), keys=new Map();
    const rescue=oceanEntry?new OceanPickup(w,active,chart):null;
    // Use the ordinary atomic account save. The safe port is a server-only
    // field. Seats and moving vehicles are deliberately process-local.
    function checkpoint(q){
      const profile=accounts.state.profiles[q.username];
      if(!profile || profile.id!==q.account)return;
      const port=q.lastDry??q.port;
      const loc=port==='home'?(q.field?'field':'pier'):port;
      const prior=profile.islandPort;
      if(!oceanEntry&&!onDeck(q))q.suit='';
      const gear=!!q.suit;
      if((prior===loc && !!profile.platformGear===gear) || w.tick<(q.retryTick??0))return;
      const before=profile.platformGear;
      try{
        profile.islandPort=loc;
        if(!gear)delete profile.platformGear;
        accounts.save();
      }catch{
        if(before)profile.platformGear=before;
        if(prior===undefined)delete profile.islandPort;
        else profile.islandPort=prior;
        q.retryTick=w.tick+120;
        w.message(q,'Port save pending. Reconnect at the previous landing.');
      }
    }
    function recovery(p){
      const id=p.profile.id;
      const q=w.players.get(keys.get(id));
      if(q && (q.returnSeat||!idle(w,q)||q.port!=='home'))return true;
      const port=p.profile.islandPort;
      return port==='snow'||w.sea.ports.has(port);
    }
    // Keep the charter checkpoint while the ordinary Reef peer is active.
    // The surveyed launch is the ladder lip in Reef coordinates.
    // One world tick may fall between a confirmed landing and the first
    // beach move. Keep only the approved waterline pose during that handoff.
    const landings=new WeakMap();
    function board(q,p,m){
      const at=m.action==='land' && chart && shorePoint(p,Date.now());
      if(!rescue?.board(q,p,m))return false;
      if(at && q.walkOut){
        const surface=at.surface??{x:p.x,z:p.z,y:0,yaw:p.yaw,moving:false};
        landings.set(p,{...at,surface,suit:q.suit,until:Date.now()+350});
      }
      return true;
    }
    function surface(p,m){
      const q=active.get(p);
      if(!q?.diving)return false;
      const near=p.zone==='reef' && p.y>=-2.35 && Math.hypot(p.x+6.8,p.z-22.4)<3.55;
      const help=q.ladderHelp;
      const stranded=m.op==='recoverDiver' && help && Date.now()-help.start>=3000 &&
        Date.now()-help.start<=32000 && Math.hypot(p.x-help.x,p.y-help.y,p.z-help.z)<1.5;
      const pickup=!!m.action;
      if(pickup && (m.op!=='surface'||!board(q,p,m))){
        reply(p,{status:'tooFar'});
        return false;
      }
      const aboard=pickup?!!q.boat:oceanEntry && m.reboard===true && reboard(w,q,p);
      if(!pickup && !aboard && (!near || m.reboard===true) && !stranded){
        reply(p,{status:'tooFar'});
        return false;
      }
      logDive(p);
      if(!pickup)rescue?.finish(q);
      q.entry=null;
      q.diving=false;
      q.watch=null;
      q.watchSwimmer=false;
      if(!pickup)q.foot={...q.foot,x:q.id%2 ? .64 : -.64,z:27,yaw:Math.PI};
      checkpoint(q);
      reply(p,{status:'dry',aboard:!!aboard,pickup});
      return true;
    }
    function leave(p){
      const q=active.get(p);
      if(!q)return;
      // Disconnect restores the dry checkpoint. It is not a landing.
      if(q.diving && !chart)logDive(p);
      if(chart)delete p.diveTrip;
      rescue?.disconnect(q,p);
      q.entry=null;
      q.diving=false;
      q.watch=null;
      q.watchSwimmer=false;
      checkpoint(q);
      q.rest=null;
      active.delete(p);
      rally.leave(p);
      w.leave(q);
    }
    function reply(p,extra){send(p.ws,{type:'islandTravel',...extra});}
    function open(p,resume,surf=false){
      if(active.has(p))return;
      const id=p.profile.id;
      const field=p.zone==='airfield' && near(p,4,30);
      const pier=p.zone==='beach' && near(p,37.5,-8.5) && !fishing.visual(p).cast;
      const away=recovery(p);
      const sand=surf&&chart&&!away&&p.zone==='beach'&&!fishing.visual(p).cast&&chart.fromSand(p);
      if(surf&&!sand)return reply(p,{status:'denied'});
      if(p.vehicleSeat || (!sand && !away && (!field && !pier || resume)))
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
      if(away && !q.returnSeat && idle(w,q) && q.port==='home'){
        q.port=p.profile.islandPort;q.field=false;q.foot=w.spawn(q);
      }
      if(!away)q.field=field;
      rescue?.reconnect(q);
      q.suit=(oceanEntry||onDeck(q))&&p.profile.diveIntroduction&&p.profile.platformGear?diveStyle(p.profile)?.look:'';
      fishing.close(p);
      active.set(p,q);
      p.zone='private';
      if(sand){
        q.field=false;
        return enterWater(p,q,{x:sand.x-platform.x,z:sand.z-platform.z,yaw:Math.atan2(sand.x+5+p.x,sand.z-144+p.z),speed:0},true);
      }
      checkpoint(q);
      publish(p,q);
    }
    function publish(p,q){
      if(!admitted(p)){leave(p);return;}
      if(q.pickup)rescue.advance(q,p);
      checkpoint(q);
      if(q.diving){
        // A dropped subscription or an empty range sends just one clear.
        if(q.watch && w.tick>=q.watch.next){
          let hull=q.watch.enabled?nearestCharter(w.sea,w.boats,p,q.watch.crew):null;
          if(q.watch.enabled && available(w,q) && p.zone==='reef'){
            const b=q.anchor.sim.boat;
            const local=reefPoint(w.sea,b.x-platform.x,b.z-platform.z);
            if(Math.hypot(p.x-local.x,p.z-local.z)<36 && p.y>=-20)
              hull={...local,id:q.anchor.id,yaw:b.yaw+w.sea.chart.reef[2]*Math.PI/180,own:true,
                ...(q.watch.crew&&hull?.id===q.anchor.id&&hull.seats?{seats:hull.seats}:{})};
          }
          const second=q.watch.crew && hull && w.boats.size>1 ?
            nearestCharter(w.sea,w.boats,p,true,hull.id) : null;
          if(rescue || hull || q.watch.seen)reply(p,{status:'overhead',tick:w.tick,hull,
            ...(second?{second}:{}),
            ...(rescue?{rescue:rescue.view(q,p),departed:rescue.warn(q)}:{})});
          q.watch.seen=!!hull;
          q.watch.next=w.tick+6;
          if(!q.watch.enabled)q.watch=null;
        }
        const h=q.ladderHelp;
        if(h && Math.hypot(p.x-h.x,p.y-h.y,p.z-h.z)>=1.5)q.ladderHelp=null;
        return;
      }
      const here=q.port==='snow' && idle(w,q);
      if(p.zone==='snowbell' && !here)rally.leave(p);
      p.zone=here?'snowbell':'private';
      if(here)Object.assign(p,q.foot,{grounded:true,updated:Date.now()});
      const state=w.view(q);
      if(oceanEntry){
        state.ocean=true;
        if(chart){
          state.openOcean=true;
          if(!q.boat&&!q.rest&&chart.launch(q))state.ladder=true;
        }
        if(q.ticket){
          state.rescue=rescue.view(q,p);
          state.departed=rescue.warn(q);
        }
        if(q.boat?.captain===q){
          const guest=rescue.candidate(q.boat);
          if(guest)state.guest=guest.id;
        }
        if(q.boat)state.jump=exitSide(w,q,movingJumps,chart)?.side??0;
        if(q.rest?.kind==='swim' && available(w,q)){
          const b=q.anchor.sim.boat;
          state.boardNear=Math.hypot(b.x-platform.x-q.rest.x,b.z-platform.z-q.rest.z)<5;
        }
      }
      // Share a single snapshot with the deck roster. A climb cannot
      // leave an underwater copy behind in a separate message stream.
      if(q.watchSwimmer){
        const window=onDeck(q) && !q.rest && closeTo(q,[.9,21],3.4);
        const origin=q.boat?state.boat:window?pane:null;
        if(origin){
          const swimmer=nearestSwimmer(w.sea,active,origin,Date.now(),q.animatedView);
          if(swimmer)state.swimmer=swimmer;
        }
      }
      if(onDeck(q))state.deck={introduced:!!p.profile.diveIntroduction};
      // Only the current player's companion goes to the walker. The garage
      // and all progress use the normal account activity protocol.
      state.garage={};
      state.pets={activeId:q.profile.pets.activeId,owned:q.profile.pets.owned.filter(x=>x.id===q.profile.pets.activeId)};
      state.riders=state.riders.filter(row=>!byId.get(row.id)?.diving);
      for(const row of state.riders){
        const rider=byId.get(row.id);
        row.character=rider?.avatar??'male-a';
        if(rider && (oceanEntry || onDeck(rider))){
          if(rider.suit)row.suit=rider.suit;
          if(rider.rest)row.rest=rider.rest;
        }
      }
      reply(p,{status:'active',state});
    }
    const byId=new Map();
    function handle(p,m){
      if(!admitted(p))return;
      if(m.op==='introduction'){
        const here=deck && !active.has(p) && p.zone==='dive_shop' && Date.now()-p.updated<2500 &&
          p.z> -1.66 && p.z<1.5 && near(p,-2.35,-3.29);
        return reply(p,{status:'introduction',ok:!!here && (!!p.profile.diveIntroduction||save(p.profile,{diveIntroduction:true}))});
      }
      if(m.op==='open'||m.op==='resume'){
        open(p,m.op==='resume',m.op==='open'&&m.surf===true);
        return;
      }
      const q=active.get(p);
      if(!q)return;
      if(rescue){
        if(q.rest?.ride)return;
        if(chart&&m.op==='ladder'&&!q.boat&&!q.rest&&!q.diving&&!w.seat(q)){
          const pos=chart.launch(q);
          if(!pos)return reply(p,{status:'blocked'});
          return enterWater(p,q,{x:pos.x-platform.x,z:pos.z-platform.z,yaw:Math.PI,speed:0},true);
        }
        if(m.op==='inviteSwimmer')return rescue.invite(q,m);
        if(m.op==='pickup'){
          if(['call','cancel'].includes(m.action))rescue.command(q,p,m);
          else if(!q.diving)board(q,p,m);
          return publish(p,q);
        }
      }
      if(q.diving){
        if(m.op==='watchCharter' && typeof m.enabled==='boolean'){
          if(!q.watch && m.enabled)q.watch={next:0,seen:false};
          if(q.watch){q.watch.enabled=m.enabled;q.watch.crew=m.crew===true;}
          return;
        }
        if(m.op==='guide' && p.zone==='reef')q.ladderHelp={start:Date.now(),x:p.x,y:p.y,z:p.z};
        if(['descend','jump','slip','submerge'].includes(m.op))reply(p,{status:'wet',entry:q.entry});
        return;
      }
      if(m.op==='watchSwimmer'){
        q.watchSwimmer=m.enabled===true;
        q.animatedView=q.watchSwimmer && m.animated===true;
        return;
      }
      if(m.op==='surface'||m.op==='recoverDiver')return reply(p,{status:'dry',aboard:!!q.boat});
      if(oceanEntry){
        if(m.op==='jump'||m.op==='slip'){
          if(q.rest?.kind==='swim')return publish(p,q);
          const point=m.op==='jump'?
            (q.boat && m.boat===q.boat.id && exitSide(w,q,movingJumps,chart)):
            (onDeck(q) && !q.rest && pierExit(q,m.side));
          if(!point || (point.side && m.side!==point.side))return reply(p,{status:'blocked'});
          if(m.op==='slip' && [...w.boats].some(b=>Math.hypot(b.sim.boat.x-platform.x-point.x,b.sim.boat.z-platform.z-point.z)<4))
            return reply(p,{status:'blocked'});
          return enterWater(p,q,point,m.float===true);
        }
        if(m.op==='submerge' && q.rest?.kind==='swim' && q.suit){
          if(q.pickup)return reply(p,{status:'blocked'});
          const {x,z,yaw}=q.rest;
          return enterWater(p,q,{x,z,yaw,speed:0});
        }
        if(m.op==='reboard' && q.rest?.kind==='swim'){
          if(reboard(w,q,p))rescue.finish(q);
          return publish(p,q);
        }
        if(m.op==='home' && q.rest?.kind==='swim')return;
      }
      if(m.op==='descend'){
        if(!onDeck(q)||q.rest||!q.suit||!p.profile.platformGear||!p.profile.diveIntroduction||
           q.suit!==diveStyle(p.profile)?.look||!closeTo(q,deck.ladder,2.45))
          return reply(p,{status:'blocked'});
        q.ladderHelp=null;
        q.watchSwimmer=false;
        rescue?.start(q);
        q.diving=true;
        q.diveId=q.ticket;
        return reply(p,{status:'wet'});
      }
      if(m.op==='change'){
        if(onDeck(q)&&!q.rest&&closeTo(q,deck.locker,2.6)&&save(p.profile,{platformGear:false})){
          q.suit='';
          if(oceanEntry)send(p.ws,{type:'progress',action:'diveStyle',operation:'equip',ok:true,text:'Gear stored.',...progress(p)});
        }
        return;
      }
      if(m.op==='wear')return equip(p,q,m.look);
      if(onDeck(q)){
        if(m.op==='home')q.rest=null;
        else if(q.rest||['sit','swim','stand','paddle'].includes(m.op))return visit(q,m);
      }
      if(m.op==='exit'){
        if(q.port!=='home'||!idle(w,q))return;
        const terminal=q.field?'airfield':'beach';
        const walk=q.walkOut;
        q.walkOut=null;
        leave(p);
        reply(p,{status:'exit',terminal,...(walk?{walk}:{})});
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
      rescue?.expire();
      for(const [p,q] of active)publish(p,q);
    },40);
    function diveTicket(p){
      const q=active.get(p);
      return q?.diving && q.suit && p.profile.platformGear && p.profile.diveIntroduction ? q.diveId : null;
    }
    function accepts(p,pose,now){
      if(!diveTicket(p))return false;
      const q=active.get(p);
      if(p.zone!=='reef'){
        const start=q.entry??{x:-6.8,z:22.4};
        return Math.hypot(pose.x-start.x,pose.z-start.z)<6;
      }
      // Allow the fastest ride and packet jitter, never a jump to another mission.
      return Math.hypot(pose.x-p.x,pose.y-p.y,pose.z-p.z)<=3+24*Math.max(0,now-p.updated)/1000;
    }
    // The shared beach is a view of existing server-authorized positions.
    // Never treat a private room, a passenger or a disconnected seat as a swimmer.
    function shorePoint(p,now){
      if(!chart)return;
      const q=active.get(p);
      const landing=landings.get(p);
      if(landing){
        if(p.zone==='private' && (!q||q.walkOut) && now<landing.until)return landing;
        landings.delete(p);
      }
      if(!q){
        if(p.zone==='beach' && now-p.updated<1800)return {x:-5-p.x,z:144-p.z};
        return;
      }
      if(!q.online || q.boat)return;
      if(q.diving && p.zone==='reef' && now-p.updated<1800){
        return {...chart.town(p.x,p.z),wet:true};
      }
      if(p.zone==='snowbell' && q.port==='snow' && !q.rest && !q.diving){
        const {x,y,z,yaw}=q.foot;
        return {...w.pier.world(x,z),wet:true,deck:{height:y+4.34,yaw:yaw+w.pier.yaw,moving:w.tick-q.stride<10}};
      }
      if(p.zone!=='private')return;
      if(q.port==='lantern' && !q.diving && !q.rest){
        const port=w.sea.ports.get(q.port), {x,z,yaw}=q.foot;
        return {x:port.x+x,z:port.z+z,wet:true,deck:{yaw,moving:w.tick-q.stride<8}};
      }
      if(onDeck(q) && !q.diving && !q.rest){
        const {x,z,yaw}=q.foot;
        return {x:platform.x+x,z:platform.z+z,wet:true,deck:{yaw,moving:w.tick-q.stride<8}};
      }
      // Cover the approval round trip before the first accepted Reef move.
      if(q.rest?.ride){
        const {x,z,yaw}=q.rest;
        return {x:platform.x+x,z:platform.z+z,wet:true,deck:{yaw,moving:false},tender:true};
      }
      const at=q.diving?q.entry:q.rest?.kind==='swim'?q.rest:null;
      if(!at)return;
      const {x,z}=q.diving?at:reefPoint(w.sea,at.x,at.z);
      const yaw=at.yaw+chart.reef[2]*Math.PI/180;
      return {...chart.town(x,z),wet:true,suit:q.suit,surface:{x,z,y:0,
        yaw:Math.atan2(Math.sin(yaw),Math.cos(yaw)),moving:!!at.moving}};
    }
    // A seated player may see nearby swimmers. Seats themselves are drawn
    // only from the fleet snapshot, never as duplicate walking ghosts.
    function shoreEye(p,now){
      const q=active.get(p);
      if(chart && q?.online && q.boat){
        const {x,z}=q.boat.sim.boat;
        return {x,z,wet:true};
      }
      return shorePoint(p,now);
    }
    return {oceanEntry,chart,shoreEye,shorePoint,diveTicket,accepts,handle,leave,recovery,surface,diving:p=>!!active.get(p)?.diving,active:p=>active.has(p),close(){clearInterval(timer);for(const p of active.keys())leave(p);}};
  };
}
