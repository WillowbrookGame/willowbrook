import kit from './maker_barn.json' with {type:'json'};

// One disposable board per world. No edit owner to strand on disconnect.
// An action addresses exactly the revision the player was looking at.
export function createMakerBarn() {
  let cells = [...kit.starter], revision = 0, launched = null, builderId = null;
  const near = (p, radius) => p.zone === 'town' &&
    Math.hypot(p.x - kit.x, p.z - kit.z) <= radius;
  function view(p, now, visiblePlayers = []) {
    if (!near(p, 20)) return null;
    const age = launched === null ? -1 : Math.min(60000, Math.max(0, now - launched));
    // Use the same visibility rules as Town. Never retain a player's name on the board.
    const builder = builderId === p.profile.id ? p.profile.username :
      visiblePlayers.find(row => row.id === builderId)?.alias ?? '';
    return {cells, revision, age, builder};
  }
  function handle(p, m, now) {
    if (!near(p, kit.reach) || p.x < kit.x - 2.5 || Math.abs(p.y) > .55 ||
        !p.grounded || !p.updated || now - p.updated > 2500 || p.vehicleSeat || p.rest ||
        p.skate?.mode === 'riding') return 'Stand beside the bench first';
    if (m.revision !== revision) return 'The track changed. Try again';
    if (m.action === 'place') {
      if (!Number.isInteger(m.slot) || m.slot <= 0 || m.slot >= cells.length-1 ||
          !Number.isInteger(m.piece) || m.piece < 0 || m.piece > 8) return 'Choose a track piece';
      if (cells[m.slot] === m.piece) return 'Choose a different piece';
      cells[m.slot] = m.piece;
    } else if (m.action === 'clear') cells.fill(0);
    else if (m.action === 'starter') cells = [...kit.starter];
    else if (m.action !== 'go' && m.action !== 'reset') return 'Unknown bench action';
    launched = m.action === 'go' ? now : null;
    builderId = p.profile.id;
    revision++;
    return '';
  }
  return {view, handle};
}
