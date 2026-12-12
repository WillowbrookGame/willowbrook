import {jobCatalog} from './job-catalog.js';
// Shared isolated business rooms. Interior coordinates remain world-relative for jobs.
export const {businessDefinitions}=jobCatalog;
export function businessAt(id){return typeof id==='string'&&Object.hasOwn(businessDefinitions,id)?businessDefinitions[id]:null;}
export function insideBusiness(id,x,z){const b=businessAt(id);return !!b&&Number.isFinite(x)&&Number.isFinite(z)&&Math.abs(x-b.x)<=b.halfWidth&&Math.abs(z-b.z)<=b.halfDepth;}
export function nearBusinessExit(id,x,z){const b=businessAt(id);return !!b&&insideBusiness(id,x,z)&&Math.hypot(x-b.exitX,z-b.exitZ)<=2;}
export function canEnterBusiness(id,p){const b=businessAt(id);return !!b&&!!p&&p.interiorHome==null&&p.interiorBusiness==null&&p.carId==null&&Number.isFinite(p.x)&&Number.isFinite(p.z)&&Math.hypot(p.x-b.doorX,p.z-b.doorZ)<=3;}
export function sameRoom(a,b){return (a.interiorHome??null)===(b.interiorHome??null)&&(a.interiorBusiness??null)===(b.interiorBusiness??null);}


