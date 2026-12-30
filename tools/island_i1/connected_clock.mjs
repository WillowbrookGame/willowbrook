// D1. Only the host chooses a schedule. All boundaries on the wire are UTC
// milliseconds, so a future city/solar schedule can replace localDay alone.
const minute = 60000;
const phases = ['Sunrise','Day','Sunset','Night'];

function localDay(now) {
  const date = new Date(now);
  // Construct each boundary in civil time. Adding 24 hours would drift at DST.
  const at = (day,hour) => new Date(date.getFullYear(),date.getMonth(),date.getDate()+day,hour).getTime();
  const day = now < at(0,6) ? -1 : 0;
  return [at(day,6),at(day,7),at(day,18),at(day,19),at(day+1,6),at(day+1,7)];
}

function acceleratedDay(now) {
  const start = Math.floor(now/(36*minute))*36*minute;
  return [0,3,21,24,36,39].map(offset=>start+offset*minute);
}

export function worldClock(mode='local') {
  if(mode==='off')return null;
  if(mode!=='local' && mode!=='fast')throw Error('Expected --clock=local, fast or off');
  const schedule = mode==='fast' ? acceleratedDay : localDay;
  return (serverMs=Date.now())=>{
    const bounds = schedule(serverMs);
    const i = bounds.findIndex(t=>t>serverMs)-1;
    return {serverMs,nightMs:bounds[3],phase:phases[i],startMs:bounds[i],endMs:bounds[i+1],nextEndMs:bounds[i+2]};
  };
}
