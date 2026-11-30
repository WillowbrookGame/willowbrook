import {plots} from './town-layout.js';

export const blockSize=8, blockLimit=13; // Covers the current 100-profile ceiling.
export function neighborhoodLotAddress(id){
 if(!Number.isSafeInteger(id))return null;
 const index=id-plots.length;
 if(index<0||index>=blockSize*blockLimit)return null;
 return {zone:'neighborhood',block:Math.floor(index/blockSize),lot:index%blockSize};
}
export function neighborhoodDoor(id){
 const address=neighborhoodLotAddress(id);
 if(!address)return null;
 const x=[-27,-9,9,27][address.lot%4],side=address.lot<4?1:-1;
 return {...address,x,z:-12.42*side,side,mailbox:[x+2.2*side,-8.6*side]};
}
