import {readFileSync} from 'node:fs';

const route=JSON.parse(readFileSync(new URL('./reef_kingdom.json',import.meta.url),'utf8'));
const sites=[route.home,...route.crabs];
const course=[route.school,...route.gates];
const dives=new WeakMap();
const near=(p,[x,y,z],r)=>Math.hypot(x-p.x,y-p.y,z-p.z)<=r;

export function coralRescues(profile){
 const flags=profile.coralRescues;
 return Number.isInteger(flags)&&flags>=0&&flags<16?flags:0;
}

function dive(p){
 if(!dives.has(p))dives.set(p,{leg:0,round:-1,spots:[]});
 return dives.get(p);
}

export function coralPrizes(p){
 const wins=p.profile.coralWins??[0,0,0,0],bag=p.profile.coralBag??0;
 const round=Math.min(...wins.slice(1)),run=dive(p);
 if(run.round!==round){
  // Draw one hiding place per region, then deal the shells in random order.
  const width=route.shells.length/3;
  const choices=[0,1,2].map(i=>i*width+Math.floor(Math.random()*width));
  for(let i=2;i>0;i--){
   const j=Math.floor(Math.random()*(i+1));
   [choices[i],choices[j]]=[choices[j],choices[i]];
  }
  run.spots=choices.map((spot,i)=>run.spots[i]===spot?
    spot-(spot%width)+(spot+1)%width:spot);
  run.round=round;
 }
 return {wins,bag,spots:run.spots};
}

export function observeCoral(p,pose){
 if(pose.zone!=='reef'){if(dives.has(p))dive(p).leg=0;return;}
 const run=dive(p);
 if(run.leg<course.length&&near(pose,course[run.leg],7.5))run.leg++;
}

export function finishCoralRescue(accounts,p,m,now){
 const {site,round,pickup}=m;
 if(p.zone!=='reef'||!Number.isInteger(site)||site<0||site>=sites.length||
    typeof pickup!=='boolean'||!Number.isSafeInteger(round)||round<1)return false;
 const {wins,bag,spots}=coralPrizes(p);
 const bit=1<<(site-1),profile=p.profile,run=dive(p);
 if(!pickup&&wins[site]===round)return true; // Lost acknowledgment.
 if(round!==wins[site]+1||!(now-p.updated<=2500))return false;
 if(site>0&&wins[site]!==run.round)return false;
 const nextWins=wins.slice();
 let nextBag=bag,nextFlags=coralRescues(profile),earned=0;
 if(pickup){
  if(site===0)return false;
  if(bag&bit)return true;
  if(!near(p,route.shells[spots[site-1]],2.15))return false;
  nextBag|=bit;
 }else{
  if(!near(p,sites[site],site===0?9.5:3.9))return false;
  if(site===0?run.leg!==course.length:!(bag&bit))return false;
  if(site>0)nextBag&=~bit;
  nextFlags|=1<<site;
  nextWins[site]++;
  earned=(wins[site]?route.repeat:route.first)[site];
  if(!wins.every(Boolean)&&nextWins.every(Boolean))earned+=route.setBonus;
 }
 const stars=profile.stars+earned;
 if(!Number.isSafeInteger(stars))return false;
 const before={stars:profile.stars,coralRescues:profile.coralRescues,coralWins:profile.coralWins,coralBag:profile.coralBag};
 Object.assign(profile,{stars,coralRescues:nextFlags,coralWins:nextWins,coralBag:nextBag});
 try{accounts.save();}
 catch{
  // A backup error can follow a successful atomic write. Check the receipt.
  let saved;
  try{saved=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[profile.username];}catch{}
  if(saved?.stars!==stars||saved.coralBag!==nextBag||saved.coralWins?.[site]!==nextWins[site]){
   Object.assign(profile,before);
   return false;
  }
 }
 if(site===0)run.leg=0;
 return true;
}
