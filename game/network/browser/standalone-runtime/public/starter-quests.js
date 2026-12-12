import {jobCatalog} from './job-catalog.js';
// Short optional-repeat town activities. Complete both once before first hiring.
export const {starterQuests}=jobCatalog;
export const starterQuest=id=>typeof id==='string'&&Object.hasOwn(starterQuests,id)?starterQuests[id]:null;
export function starterEligible(starter){return starter?.unlocked===true||Object.keys(starterQuests).every(id=>Number.isFinite(starter?.completed?.[id]));}
export function currentStarterTask(starter){const r=starter?.run;return r?starterQuest(r.quest)?.steps[r.step]||null:null;}
