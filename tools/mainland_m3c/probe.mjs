import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {survey} from '../mainland_m2/survey.mjs';
const base=process.argv[2],{at}=survey(join(base,'data'));
for(const [name,path] of Object.entries(JSON.parse(readFileSync(join(base,'routes.json'))))){
 let old=null,count=0;
 for(let i=1;i<path.length;i++){
  const [x,z]=path[i-1],[a,b]=path[i];
  for(let k=0;k<24;k++){
   const u=x+(a-x)*k/24,v=z+(b-z)*k/24;
   const p=at(u,v);
   const issue=!p?(u>=-150&&u<=81.7&&v>=-130&&v<=59.8?null:'missing'):p.y<-.18?'wet':null;
   if(issue&&old!==issue)console.log(name,i,issue,u,v,p?.y);
   if(issue)count++;
   old=issue;
  }
 }
 console.log(name,count,'unsupported samples');
 if(count)process.exitCode=1;
}
