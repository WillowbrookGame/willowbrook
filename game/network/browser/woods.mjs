import {readFileSync} from 'node:fs';

const {mill, pieces, valley} = JSON.parse(readFileSync(new URL('./woods_route.json', import.meta.url)));
const targets = [...pieces, mill];
const valleyTargets = [...valley.pieces, mill];
// Each bit permanently identifies one original hiding place, in route order.
const allFitted = (1 << pieces.length) - 1;

function fitted(profile) {
  const mask = profile.woodsPaddles;
  return Number.isInteger(mask) && mask >= 0 && mask <= allFitted ? mask : 0;
}

// Future activities should check the signed-in profile on the server.
export function hasCompletedPaddleHunt(profile) {
  return fitted(profile) === allFitted;
}

export function createWheel(store) {
  // Only fitted paddles belong to the profile. A loose one stays with its connection.
  const carrying = new WeakMap();
  const failed = new WeakSet();

  function leave(p) {
    carrying.delete(p);
    failed.delete(p);
  }

  function save(profile, next) {
    const previous = profile.woodsPaddles;
    profile.woodsPaddles = next;
    if (!store) return true; // Invite-only players have a temporary profile.
    try {
      store.save();
      return true;
    } catch {
      // A write may have reached disk before the store reported an error.
      try {
        const data = JSON.parse(readFileSync(store.accountFile, 'utf8'));
        if (data.profiles[profile.username]?.woodsPaddles === next) return true;
      } catch {}
      if (previous === undefined) delete profile.woodsPaddles;
      else profile.woodsPaddles = previous;
      return false;
    }
  }

  function interact(p, index, now) {
    if (p.zone !== 'woods' || !p.grounded || now - p.updated > 1800 ||
        !Number.isInteger(index) || index < 0 || index >= targets.length) return;
    const [x, y, z] = (p.riverValley ? valleyTargets : targets)[index];
    if (Math.hypot(x-p.x, y-p.y, z-p.z) > 3.25) return;
    const mask = fitted(p.profile);
    if (index !== pieces.length) {
      if (!carrying.has(p) && !(mask & (1 << index))) carrying.set(p, index);
      return;
    }
    if (!carrying.has(p)) return;
    const next = mask | (1 << carrying.get(p));
    if (next === mask || save(p.profile, next)) leave(p);
    else failed.add(p);
  }

  function view(p) {
    const mask = fitted(p.profile);
    const self = p.profile.id;
    const slots = pieces.map((_, i) => mask & (1 << i) ? -1 : carrying.get(p) === i ? self : 0);
    return {slots, self, ...(failed.has(p) ? {saveFailed:true} : {})};
  }

  return {interact, leave, view, hasPaddle: p => carrying.has(p)};
}
