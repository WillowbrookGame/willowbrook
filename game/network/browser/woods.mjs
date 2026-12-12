import {readFileSync} from 'node:fs';

const {mill, pieces} = JSON.parse(readFileSync(new URL('./woods_route.json', import.meta.url)));

// Scoped to this server instance. Never write wheel state to the account store.
export function createWheel() {
  const slots = pieces.map(() => 0);
  const targets = [...pieces, mill];

  function reconcile(players) {
    const woods = players.filter(p => p.zone === 'woods');
    if (!woods.length) slots.fill(0);
    for (const [i, owner] of slots.entries()) {
      if (owner > 0 && !woods.some(p => p.profile.id === owner)) slots[i] = 0;
    }
  }

  function interact(p, index, now) {
    if (p.zone !== 'woods' || !p.grounded || now - p.updated > 1800 ||
        !Number.isInteger(index) || index < 0 || index >= targets.length) return;
    const [x, y, z] = targets[index];
    if (Math.hypot(x-p.x, y-p.y, z-p.z) > 3.25) return;
    const held = slots.indexOf(p.profile.id);
    if (index === pieces.length) {
      if (held !== -1) slots[held] = -1;
    } else if (slots[index] === 0 && held === -1) {
      slots[index] = p.profile.id;
    }
  }

  return {reconcile, interact, view: p => ({slots, self: p.profile.id})};
}
