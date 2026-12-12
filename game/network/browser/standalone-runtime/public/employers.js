import {jobCatalog} from './job-catalog.js';
import {atJobTask} from './job-tasks.js';
export const {employerSites,jobEmployer}=jobCatalog;
export const employerFor=name=>typeof name==='string'&&Object.hasOwn(jobEmployer,name)?employerSites[jobEmployer[name]]:null;
export const atEmployer=(position,name)=>atJobTask(position,employerFor(name));

