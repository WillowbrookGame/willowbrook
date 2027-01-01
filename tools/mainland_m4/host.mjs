import assert from 'node:assert/strict';
import {mainland} from '../mainland_m3a/land.mjs';

const route = mainland(process.argv[2], {park:true});
const classic = mainland(process.argv[2]);
const walker = {mainland:true, zone:'town', x:-506.625, z:-204.375, grounded:true, y:-3.646};
const rider = {...walker, x:-522, z:-192, y:0, skate:{mode:'riding'}};
assert(route.accepts(walker));
assert(route.accepts(rider));
assert(!classic.accepts(walker));
assert(!classic.accepts(rider));
assert(route.accepts({...walker, x:-535, z:-211, y:3.24}));
assert(!route.accepts({...walker, y:-4.1}));
assert(!route.accepts({...walker, x:-522}));
assert(!route.accepts({...walker, grounded:false, coastDepth:1}));
assert(route.accepts({...rider, x:-620})); // M5 extends cosmetic riding to dry terrain.
assert(!route.accepts({...rider,x:-2200}));
assert(!route.accepts({...rider, vehicleSeat:true}));
assert(!route.accepts({...rider, mainland:false}));
assert(!route.accepts({...rider, zone:'skatepark'}));
const spectator={...walker,x:-554,y:0,z:-20,yaw:0,cedarLane:true};
const local={...spectator,zone:'neighborhood',housingBlock:3,x:0,z:0,mapleLane:true,fourStreets:true,
  skate:{mode:'dropped',at:[-553,0,-20]}};
const board=p=>route.nearby(spectator,p,{})?.skate;
assert.equal(board(local),local.skate);
assert.equal(board({...local,skate:{mode:'dropped',at:[-670,0,-20]}}),undefined);
assert.equal(board({...local,vehicleSeat:true}),undefined);
assert.equal(board({...local,coastDepth:1,skate:null}),undefined);
assert.equal(classic.nearby(spectator,local,{}).skate,undefined);
assert(!route.accepts({...walker,coastDepth:1,skate:local.skate}));
console.log("Park bounds, pool, half-pipe, dry ground, classic host and cosmetic rider checks passed.");
