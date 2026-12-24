// Shared glass cabin timetable, mirrored by bank_elevator_timetable.gd for native LAN.
const rideMs=4800;
const stops=[[-48.852857,0.08,-47.08],[-51.702857,12.11,-47.08]];
const cabin=[-49.952857,-48.129004];
export function createBankElevator(){
 let from=0,to=0,end=0,serial=0,rider=null,doors=false;
 return {
  request(peer,floor,board,now){
   if((floor!==0&&floor!==1)||typeof board!=='boolean'||peer.zone!=='town'||peer.grounded!==true||peer.vehicleSeat||peer.rest||now-peer.updated>2000||now<end)return false;
   const [x,y,z]=stops[floor];
   if(Math.abs(peer.y-y)>=.8||(board?Math.hypot(peer.x-cabin[0],peer.z-cabin[1])>.92:Math.hypot(peer.x-x,peer.z-z)>1.8))return false;
   if(board&&(to!==floor||!doors))return false;
   from=to;to=board?1-floor:floor;rider=board?peer:null;doors=true;
   serial++;end=now+(from===to?0:rideMs);
   return true;
  },
  snapshot(viewer,now){const left=Math.max(0,Math.min(rideMs,end-now));return [from,to,left,serial,rider===viewer,left===0&&doors?to:-1];},
  release(peer){if(peer===rider)rider=null;},
 };
}
