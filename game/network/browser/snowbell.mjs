// A five-seat lobby and ordered input stream. Never accept a client clock,
// slot, appearance or finishing position. Each screen runs race.gd at 60 Hz.
import {randomInt} from 'node:crypto';

export function createRally({send, describe, present}) {
  let seats = [], frame = 0, racing = false, refresh = 0, lastSeed = 0;
  let track = 0;
  const reply = (peer, packet) => send(peer.ws, {type:'rally', ...packet});
  function publish(action) {
    const people = seats.map(s => s.driver);
    seats.forEach(({peer}, slot) => reply(peer, {action, slot, people, seed:lastSeed, track}));
  }
  function leave(peer) {
    const seat = seats.find(s => s.peer === peer);
    if (!seat) return;
    seat.peer = null;
    if (!racing || seats.every(s => !s.peer)) {
      seats = seats.filter(s => s.peer);
      racing = false;
      publish('lobby');
    }
  }
  function handle(peer, {action, cmd}) {
    if (action === 'leave') return leave(peer);
    if (peer.zone !== 'snowbell') return;
    const seat = seats.find(s => s.peer === peer);
    if (action === 'join' && !seat) {
      if (racing || seats.length >= 5) return reply(peer,{action:'busy'});
      if (!seats.length) track = Number.isInteger(cmd) && cmd >= 0 && cmd < 4 ? cmd : 0;
      seats.push({peer, driver:describe(peer), cmd:10, use:false});
      publish('lobby');
    } else if (action === 'start' && seat && seat === seats[0] && !racing) {
      racing = true;
      frame = 0;
      let seed = randomInt(1, 2147483646);
      if (seed % 3 === lastSeed % 3) seed++;
      lastSeed = seed;
      publish('start');
    } else if (action === 'drive' && racing && seat && Number.isInteger(cmd)
               && cmd >= 0 && cmd <= 511 && (cmd & 31) <= 20) {
      seat.cmd = cmd & ~64;
      seat.use ||= !!(cmd & 64);
    }
  }
  function tick(now) {
    if (!seats.length) return;
    for (const {peer} of seats) {
      if (peer && (!present(peer) || peer.zone !== 'snowbell')) leave(peer);
    }
    if (!racing) {
      if (now >= refresh) { refresh = now + 1000; publish('lobby'); }
      return;
    }
    const inputs = seats.map(seat => {
      const value = seat.peer ? seat.cmd | (seat.use ? 64 : 0) : -1;
      seat.use = false;
      return value;
    });
    for (const {peer} of seats) if (peer) reply(peer, {action:'step', frame, inputs});
    if (++frame > 3600) { seats = []; racing = false; }
  }
  return {tick, handle, leave};
}
