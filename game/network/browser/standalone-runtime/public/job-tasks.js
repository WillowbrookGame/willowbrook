import {jobCatalog} from './job-catalog.js';
export const {parcelStation,deliveryDestinations,workTaskDefinitions,nurseryPotting}=jobCatalog;
export const {station:nurseryStation,tasks:nurseryTasks}=workTaskDefinitions.nursery;
export const deliveryStop=id=>deliveryDestinations.find(t=>t.id===id)||deliveryDestinations.find(t=>t.id==='cafe');
export function atJobTask(position,task){return !!position&&!!task&&position.interiorHome==null&&(position.interiorBusiness??null)===(task.interiorBusiness??null)&&position.carId==null&&!position.rest&&!position.playground&&[position.x,position.z].every(Number.isFinite)&&Math.hypot(position.x-task.x,position.z-task.z)<=task.radius;}
export function currentJobTask(job,work){if(work?.taskRun&&workTaskDefinitions[work.name])return workTaskDefinitions[work.name].tasks[work.taskRun.step]||null;if(job?.stage==='pickup')return parcelStation;if(job?.stage==='deliver')return deliveryStop(job.destination);return null;}
