import {jobCatalog} from './job-catalog.js';
// Shared prices and job-board definitions. The server validates all spending and rewards.
export const furniturePrices=Object.freeze({chair:2,plant:2,rug:3,lamp:3,table:5});
export const petPrice=8;
export const {jobBoard,workDefinitions,classTiers}=jobCatalog;
export function workReward(name,classes){return classTiers[(classes?.[name]?.tier||0)-1]?.reward??3;}
export const economy=Object.freeze({furniturePrices,petPrice,jobBoard,workDefinitions,classTiers});



export function atVetDesk(p){const v={x:-18,z:-49};return !!p&&p.interiorBusiness==='vet'&&p.interiorHome==null&&p.carId==null&&Number.isFinite(p.x)&&Number.isFinite(p.z)&&Math.abs(p.x-v.x)<=2.4&&p.z>=v.z-.1&&p.z<=v.z+2.5;}

export function atLibraryDesk(p){const v=workDefinitions.library;return !!p&&p.interiorBusiness==='library'&&p.interiorHome==null&&p.carId==null&&Number.isFinite(p.x)&&Number.isFinite(p.z)&&Math.abs(p.x-v.x)<=2.4&&p.z>=v.z-.1&&p.z<=v.z+2.5;}
