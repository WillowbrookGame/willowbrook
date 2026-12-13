import {jobCatalog} from './job-catalog.js';
// Optional repeatable town activities. Hiring does not depend on them.
export const {starterQuests}=jobCatalog;
export const starterQuest=id=>typeof id==='string'&&Object.hasOwn(starterQuests,id)?starterQuests[id]:null;
export function currentStarterTask(starter){const r=starter?.run;return r?starterQuest(r.quest)?.steps[r.step]||null:null;}
