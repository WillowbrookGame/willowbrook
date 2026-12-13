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
 for (const scenario of ['held', 'in flight', 'expired', 'revoked', 'left']) {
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
  if (pending) {
   await pending;
   assert.equal(state.profiles.alice.stars, beforeA + 10, 'Final response survived its requester disconnecting');
  }
  await view(peerB);
  await view(peerB);
  const eligible = scenario === 'held' || scenario === 'in flight';
  const saved = JSON.parse(readFileSync(accountFile, 'utf8')).profiles;
  assert.equal(saved.alice.stars, beforeA + (eligible ? 10 : 0), scenario);
  assert.equal(saved.alice.paintballReceipts.length, receipts + Number(eligible), scenario);
  assert.equal(saved.bob.stars, beforeB + 7, scenario);
  assert.deepEqual(updatedStars, ['bob'], 'Only connected players receive wallet notifications');
  assert.equal(sent.at(-1).m.view.rewardStars, 7);
 }
 console.log('PASS held Paintball winner paid once, including in-flight scoring, with expired, revoked and retired slots excluded');
 console.log('PASS: Paintball online Stars rewards, idempotency, persistence, and two distinct human avatars');
} finally {
 rmSync(dir, {recursive: true, force: true});
}
