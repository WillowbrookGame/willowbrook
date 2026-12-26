// A voluntary start signal for friends. No extra tick, simulation, prizes or saved results.
export function createClimbRace() {
 const ready = new Set();
 let start = 0, winner = '', end = 0;
 const atStart = p => p.zone === 'balloon_climb' && p.grounded &&
   Math.abs(p.x) <= 4.3 && Math.abs(p.z) <= 3.3 && Math.abs(p.y) < .25;
 function reset() {
  ready.clear();
  start = 0; end = 0; winner = '';
 }
 function request(p, action, now) {
  if (action === 'leave') ready.delete(p);
  if (action === 'join' && (!start || start > now + 500) && atStart(p)) ready.add(p);
 }
 function advance(online, now) {
  if (!ready.size && !start) return;
  for (const p of ready) {
   if (p.zone !== 'balloon_climb' || !online.includes(p) || ((!start || start > now) && !atStart(p))) ready.delete(p);
  }
  if (!ready.size || (end && now >= end)) return reset();
  if (start > now && ready.size < 2) {start = 0; end = 0;}
  if (!start && ready.size >= 2) {
   start = now + 3500;
   end = start + 7200000;
  }
  if (!start || now < start || winner) return;
  if (ready.size < 2) return reset();
  for (const p of ready) {
   if (p.grounded && Math.abs(p.y-900)<.25 && Math.abs(p.x)<=4.6 && Math.abs(p.z+3185)<=3.5) {
    winner = p.profile.username;
    end = now + 12000;
    break;
   }
  }
 }
 function view(p,now) {
  return {joined:ready.has(p),count:ready.size,ms:start ? Math.max(0,start-now) : -1,
          winner:ready.has(p) ? winner : ''};
 }
 return {request, advance, view};
}
