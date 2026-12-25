import assert from 'node:assert/strict';
import {mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createPaintballRewards} from './paintball_rewards_preview.mjs';
import {createPrivatePaintballMatches} from './paintball_matches_preview.mjs';

const dir = mkdtempSync(join(tmpdir(), 'wb-pb-rewards-'));
try {
 const accountFile = join(dir, 'accounts.json');
 const state = {
  profiles: {
   alice: {id: 'acct-a', username: 'alice', stars: 3, character: 'female-b'},
   bob: {id: 'acct-b', username: 'bob', stars: 1, character: 'robot'},
  },
 };
 const store = {
  accountFile,
  state,
  save() {
   writeFileSync(accountFile, JSON.stringify(state));
  },
 };
 const rewards = createPaintballRewards(store);

 // 1. Direct online reward check: 1st=+10, 2nd=+7, 3rd=+5, idempotent per match id, persisted.
 assert.equal(rewards.awardOnline(state.profiles.alice, 1, 'pb_match_0001'), 10);
 assert.equal(state.profiles.alice.stars, 13);
 assert.equal(rewards.awardOnline(state.profiles.alice, 1, 'pb_match_0001'), 10);
 assert.equal(state.profiles.alice.stars, 13);
 assert.equal(rewards.awardOnline(state.profiles.bob, 2, 'pb_match_0001'), 7);
 assert.equal(state.profiles.bob.stars, 8);
 const saved1 = JSON.parse(readFileSync(accountFile, 'utf8'));
 assert.equal(saved1.profiles.alice.stars, 13);
 assert.equal(saved1.profiles.bob.stars, 8);

 // 2. Private match start forwards two distinct saved human avatars to the worker
 //    and awards Stars once when the authority reports phase === 'finished'.
 let openedHumans = null;
 const sent = [];
 const updatedStars = [];
 let clock = 5000;
 let winnerLeft = false;
 const worker = {
  healthy: () => true,
  async call(op, payload) {
   if (op === 'open') {
    openedHumans = payload.humans;
    return {ok: true};
   }
   if (op === 'view') {
    return {
     ok: true,
     view: {
      phase: 'finished',
      round: 3,
      selfSlot: payload.slot,
      hostSlot: '1',
      ranking: [
       {slot: '1', alias: 'alice', score: 12, rank: 1, bot: false, left: winnerLeft},
       {slot: '2', alias: 'bob', score: 8, rank: 2, bot: false, left: false},
      ],
      players: [],
      events: [],
     },
    };
   }
   return {ok: true};
  },
 };
 const peerA = {profile: state.profiles.alice};
 const peerB = {profile: state.profiles.bob};
 const matches = createPrivatePaintballMatches({
  worker,
  now: () => clock,
  admitted: p => !!p?.profile,
  send: (p, m) => sent.push({p, m}),
  hideFromWorld: () => {},
  character: p => p.character || 'male-a',
  rewards,
  onStarsUpdated: p => updatedStars.push(p.profile.username),
 });
 const lobby = {
  revision: 1,
  slots: [
   {id: 1, account: 'acct-a', alias: 'alice', peer: peerA},
   {id: 2, account: 'acct-b', alias: 'bob', peer: peerB},
  ],
 };
 const started = await matches.start(lobby, lobby.slots[0], 1);
 assert.equal(started.ok, true);
 assert.deepEqual(openedHumans, [
  {slot: '1', alias: 'alice', avatar: 'female-b'},
  {slot: '2', alias: 'bob', avatar: 'robot'},
 ]);
 const enterA = sent.find(x => x.p === peerA && x.m.action === 'enter');
 assert.ok(enterA);
 await matches.handle(peerA, {type: 'paintballMatch', action: 'view', epoch: enterA.m.epoch}, 5000);
 const viewA = sent.find(x => x.p === peerA && x.m.action === 'view');
 assert.equal(viewA.m.view.rewardStars, 10);
 assert.equal(state.profiles.alice.stars, 23);
 assert.equal(state.profiles.bob.stars, 15);
 assert.deepEqual(updatedStars.sort(), ['alice', 'bob']);

 // A finished match refuses resume. Pay the saved account during the hold
 // even if the original socket and its profile binding have already gone.
 for (const scenario of ['held', 'in flight', 'expired', 'revoked', 'left', 'resumed']) {
  matches.unavailable();
  peerA.profile = state.profiles.alice;
  const beforeA = peerA.profile.stars, beforeB = peerB.profile.stars;
  const receipts = peerA.profile.paintballReceipts.length;
  sent.length = updatedStars.length = 0;
  winnerLeft = scenario === 'left';
  assert.ok((await matches.start(lobby, lobby.slots[0], 1)).ok);
  const epoch = sent.find(x => x.p === peerB && x.m.action === 'enter').m.epoch;
  const view = peer => matches.handle(peer, {type: 'paintballMatch', action: 'view', epoch}, clock);
  const pending = scenario === 'in flight' ? view(peerA) : null;
  assert.ok(matches.disconnect(peerA, clock, {revoke: scenario === 'revoked'}));
  peerA.profile = null;
  clock += scenario === 'expired' ? 20000 : 100;
  if(scenario==='resumed'){
   peerA.profile=state.profiles.alice;
   assert.ok(await matches.resume(peerA,clock));
   await view(peerA);
  }
  if (pending) {
   await pending;
   assert.equal(state.profiles.alice.stars, beforeA + 10, 'Final response survived its requester disconnecting');
  }
  await view(peerB);
  await view(peerB);
  const eligible = ['held','in flight','resumed'].includes(scenario);
  const saved = JSON.parse(readFileSync(accountFile, 'utf8')).profiles;
  assert.equal(saved.alice.stars, beforeA + (eligible ? 10 : 0), scenario);
  assert.equal(saved.alice.paintballReceipts.length, receipts + Number(eligible), scenario);
  assert.equal(saved.bob.stars, beforeB + 7, scenario);
  assert.deepEqual(updatedStars, scenario==='resumed'?['alice','bob']:['bob'], 'Only connected players receive wallet notifications');
  assert.equal(sent.at(-1).m.view.rewardStars, 7);
 }
 console.log('PASS held Paintball winner paid once, including in-flight scoring, with expired, revoked and retired slots excluded');

 // No player sends another packet. Only the server clock can collect results.
 matches.unavailable();
 peerA.profile = state.profiles.alice;
 winnerLeft = false;
 sent.length = updatedStars.length = 0;
 const before = structuredClone(state.profiles);
 const call = worker.call;
 let activePolls=0;
 worker.call=async(op,payload)=>{
  if(op!=='view')return call(op,payload);
  if(payload.resultsOnly){activePolls++;return {ok:false};}
  return {ok:true,view:{phase:'playing',players:[]}};
 };
 assert.ok((await matches.start(lobby,lobby.slots[0],1)).ok);
 const activeEpoch=sent.find(x=>x.m.action==='enter').m.epoch;
 const activeView=peer=>matches.handle(peer,{type:'paintballMatch',action:'view',epoch:activeEpoch},clock);
 for(let i=0;i<100;i++){
  clock+=90;
  await activeView(peerA);
  await activeView(peerB);
  matches.tick(clock);
 }
 console.log('Result queries during 100 healthy ticks:',activePolls);
 assert.equal(activePolls,0);
 matches.tick(clock+=270);
 assert.equal(activePolls,1,'Missing responses must restart collection');
 matches.unavailable();
 sent.length=0;
 let polls = 0, finishPoll;
 worker.call = async (op, payload) => {
  if (op !== 'view') return call(op, payload);
  if(payload.slot)return {ok:true,view:{phase:'playing',players:[]}};
  assert.equal(payload.resultsOnly, true);
  assert.ok(!Object.hasOwn(payload, 'slot'));
  polls++;
  if (polls === 1) return {ok: false, view: {}};
  const result = await call(op, payload);
  if (polls === 2 || polls === 4) await new Promise(resolve => {finishPoll = resolve;});
  return result;
 };
 const tick = async (ms = 300) => {
  matches.tick(clock += ms);
  await new Promise(resolve => setImmediate(resolve));
 };
 const outage = async () => {
  assert.ok((await matches.start(lobby, lobby.slots[0], 1)).ok);
  const epoch=sent.findLast(x=>x.m.action==='enter').m.epoch;
  await matches.handle(peerB,{type:'paintballMatch',action:'view',epoch},clock);
  assert.ok(matches.disconnect(peerA, clock));
  assert.ok(matches.disconnect(peerB, clock));
 };
 await outage();
 await tick(90);
 await tick(90);
 assert.equal(polls, 1);
 assert.deepEqual(state.profiles, before, 'No payout before final scoring');
 await tick();
 await tick();
 assert.equal(polls, 2, 'Only one request may be outstanding');
 const save = store.save;
 store.save = () => {store.save = save; throw Error('Synthetic first reward write failure');};
 finishPoll();
 await tick(1);
 assert.equal(state.profiles.alice.stars, before.alice.stars);
 assert.equal(state.profiles.bob.stars, before.bob.stars + 7);
 await tick();
 await tick();
 assert.equal(polls, 3, 'Stop polling once both rewards are saved');
 assert.deepEqual(updatedStars, []);
 const paid = JSON.parse(readFileSync(accountFile, 'utf8')).profiles;
 for (const [name, amount] of [['alice', 10], ['bob', 7]]) {
  assert.equal(paid[name].stars, before[name].stars + amount);
  assert.equal(paid[name].paintballReceipts.length, before[name].paintballReceipts.length + 1);
 }
 matches.unavailable();
 await outage();
 await tick();
 matches.unavailable();
 finishPoll();
 await tick();
 assert.deepEqual(state.profiles, paid, 'Late standings from a closed match are ignored');
 console.log('PASS server settles a shared outage without player requests, retries only unpaid Stars and ignores late results');
 console.log('PASS: Paintball online Stars rewards, idempotency, persistence, and two distinct human avatars');
} finally {
 rmSync(dir, {recursive: true, force: true});
}
