// node ocean_mission_checks.mjs STAGE
import assert from 'node:assert/strict';
import {islandTravel} from './connected_host.mjs';
import {Crossing} from './voyage_cross.mjs';
import {observeDive,styleRequest} from '../../game/network/browser/dive_styles.mjs';
import {helpTurtle} from '../../game/network/browser/reef_turtle.mjs';
import {surveyRequest} from '../../game/network/browser/reef_survey.mjs';
import {createPreviewReefPhotos} from '../../game/network/browser/reef_photos_preview.mjs';

import {observeCoral,finishCoralRescue} from '../../game/network/browser/reef_kingdom.mjs';

const profile={username:'tester',id:1,islandPort:'reef',stars:0,diveIntroduction:true};
const accounts={state:{profiles:{tester:profile}},save(){}};
const photos=createPreviewReefPhotos(accounts);
let q,clock=1000,returns=0;
const join=Crossing.prototype.join;
Crossing.prototype.join=function(key){q=join.call(this,key);return q;};
const p={profile,zone:'town'};
const request={type:'progress',action:'diveStyle',operation:'return'};
const host=islandTravel(process.argv[2],{oceanEntry:true,openOcean:true})({
 accounts,pets:{companion:()=>null},character:()=>'female-a',admitted:()=>true,send(){},
 fishing:{close(){},visual:()=>({})},rally:{leave(){}},progress:()=>({}),
 logDive(player){
  assert(styleRequest(accounts,player,request,clock).ok);
  assert(styleRequest(accounts,player,request,clock).ok);
  returns++;
 }
});
const cmd=(op,fields={})=>host.handle(p,{op,...fields});
const deck=host.chart.deck.deck;
function stand([x,z]){q.foot={x,z};}
function sample(x,y,z,stroke=true,extra={}){
 const pose={zone:'reef',x,y,z,moving:true,stroke,...extra};
 clock+=500;
 assert(host.chart.pose(pose)&&host.accepts(p,pose,clock),JSON.stringify(pose));
 observeDive(p,pose,clock,host.diveTicket(p));
 Object.assign(p,pose,{updated:clock,seaScooter:pose.seaScooter});
}
try{
 cmd('resume');
 stand(deck.locker);
 cmd('wear',{look:'00000'});
 assert(profile.platformGear);
 stand(deck.ladder);
 cmd('descend');
 const id=host.diveTicket(p);
 assert(id);
 assert(!host.accepts(p,{x:-159,y:-3,z:43},clock));
 sample(-7,-.4,21);
 for(let i=0;i<32;i++)sample(-7-i*.5,-.4,21);
 sample(-23,-2,21);
 for(let i=0;i<10;i++)sample(-23-i,-2,21,false);
 sample(-32,-2,21,true,{seaScooter:'manta'});
 assert.equal(p.diveTrip.meters,0);
 sample(-32,-2,21);
 for(let x=-34;x>=-122;x-=2)sample(x,-2,21);
 assert.equal(p.diveTrip.meters,60);
 sample(-122,-.4,21);
 cmd('pickup',{action:'cancel',ticket:q.ticket});
 assert.equal(host.diveTicket(p),id);
 assert.equal(p.diveTrip.meters,60);
 assert(!host.surface(p,{op:'surface'}));
 assert.equal(returns,0);
 host.leave(p);
 assert.equal(returns,0);
 assert(!p.diveTrip);
 console.log('PASS equipped open-water strokes, idle drift, surface, ride, pickup cancellation, denied exit, disconnect');
 cmd('resume');
 assert(q.suit&&!q.diving);
 stand(deck.ladder);
 cmd('descend');
 assert(host.diveTicket(p)!==id);
 sample(-7,-1,21);
 assert.equal(p.diveTrip.meters,0);
 for(let x=-9;x>=-43;x-=2)sample(x,-2,21);
 for(let x=-41;x<=-7;x+=2)sample(x,-2,21);
 sample(-7,-.4,21);
 assert(host.surface(p,{op:'surface'}));
 assert(!host.surface(p,{op:'surface'}));
 assert.equal(profile.diveStyle.dives,1);
 assert.equal(returns,1);
 // The public position switches to one deck walker at the approved landing.
 p.zone='private';
 const foot=host.shorePoint(p,clock);
 const [lx,lz]=host.chart.ladders.reef;
 assert(foot?.deck && !foot.surface && Math.abs(foot.x-lx)<1 && foot.z===lz-2);
 assert.equal(host.diveTicket(p),null);
 stand(deck.locker);
 cmd('descend');
 assert(!host.diving(p),'only the ladder can start the next dive');
 cmd('change');
 assert(!profile.platformGear&&!q.suit);
 stand(deck.ladder);
 cmd('swim');
 assert(q.rest?.kind==='swim'&&!host.diving(p));
 const swimmer=host.shorePoint(p,clock);
 assert(swimmer?.surface && !swimmer.deck && !swimmer.suit);
 console.log('PASS shared ladder switches to a walker and requires the ladder for re-entry');
 console.log('PASS fresh dive after dry reconnect, one credit, duplicated receipt and exit, ordinary swimming after locker');
 const survey=subject=>surveyRequest(accounts,photos,p,{subject,round:1},clock).ok;
 Object.assign(p,{zone:'dive_shop',updated:clock});
 assert(survey('start'));
 Object.assign(p,{zone:'reef',x:-6,y:-3,z:13});
 assert(survey('clownfish'));
 Object.assign(p,{x:-145,z:13});
 assert(!survey('gate'));
 assert.equal(profile.reefSurvey.shots,1);
 Object.assign(p,{x:0,y:-8,z:-6});
 assert(survey('gate')&&survey('gate'));
 p.zone='dive_shop';
 assert(survey('claim')&&survey('claim'));
 assert.equal(profile.stars,5);
 assert.equal(profile.reefSurvey.done,1);
 assert.deepEqual(profile.reefPhotos,['clownfish']);
 Object.assign(p,{zone:'reef',x:4.3,y:-3.25,z:10.7});
 assert(helpTurtle(accounts,p,0,clock)&&helpTurtle(accounts,p,0,clock));
 assert.equal(profile.turtleStep,1);
 console.log('PASS two photo subjects, duplicate submission and claim, 5 Stars once, turtle checkpoint replay');
 for(const [x,z] of [[-20,30],[-20,40],[-32,48],[-44,48]]){
   Object.assign(p,{x,y:-3.6,z});
   observeCoral(p,p);
 }
 const coral={site:0,round:1,pickup:false};
 assert(finishCoralRescue(accounts,p,coral,clock));
 assert(finishCoralRescue(accounts,p,coral,clock));
 assert.equal(profile.coralWins[0],1);
 assert.equal(profile.stars,10);
 console.log('PASS Coral Kingdom ordered gates and duplicate rescue');
}finally{
 host.close();
 Crossing.prototype.join=join;
}
