// Synthesize the original public-domain-in-project Starlight practice backing in stereo.
import fs from 'node:fs';
const chart=JSON.parse(fs.readFileSync(new URL('./chart.json',import.meta.url)));
const rate=22050, length=Math.ceil((chart.end+.1)*rate);
const buf=Buffer.alloc(44+length*4);
buf.write('RIFF');buf.writeUInt32LE(buf.length-8,4);buf.write('WAVEfmt ',8);
buf.writeUInt32LE(16,16);buf.writeUInt16LE(1,20);buf.writeUInt16LE(2,22);
buf.writeUInt32LE(rate,24);buf.writeUInt32LE(rate*4,28);buf.writeUInt16LE(4,32);
buf.writeUInt16LE(16,34);buf.write('data',36);buf.writeUInt32LE(length*4,40);
const left=new Float32Array(length),right=new Float32Array(length);
function note(at,dur,freq,amp,pan,timbre='pluck'){
 const start=Math.round(at*rate),n=Math.floor(dur*rate);
 for(let i=0;i<n&&i+start<length;i++){
  const t=i/rate, a=Math.min(1,t/.009)*Math.max(0,1-(t/dur)**2)*Math.exp(-t*(timbre==='cue'?18:4.6)),p=2*Math.PI*freq*t;
  const body=Math.sin(p)+.22*Math.sin(2*p+.29)+.12*Math.sin(3*p)*Math.exp(-t*12);
  const v=body*a*amp;
  left[i+start]+=v*Math.sqrt((1-pan)/2);right[i+start]+=v*Math.sqrt((1+pan)/2);
 }
}
const chords=[[130.81,164.81,196],[110,130.81,164.81],[87.31,130.81,174.61],[98,123.47,146.83]];
for(let i=0;i<15;i++){
 const t=.15+i*.75,ch=chords[Math.floor(i/4)%4];
 note(t,.53,ch[0]/2,.17,0);
 note(t+.375,.48,ch[1],.075,-.24);
 note(t+.375,.48,ch[2],.075,.30);
 if(i<2)note(t,.12,880,.11,0,'cue');
}
const melody=[523.25,659.25,783.99,659.25,587.33,523.25,698.46,659.25,783.99,659.25,587.33,523.25];
for(let i=0;i<chart.beats.length;i++){
 const cue=chart.beats[i];note(cue.at,.34,melody[i],.23,(cue.lane-1)*.18);
}
for(let i=0;i<length;i++){buf.writeInt16LE(Math.round(Math.max(-1,Math.min(1,left[i]))*32760),44+i*4);buf.writeInt16LE(Math.round(Math.max(-1,Math.min(1,right[i]))*32760),46+i*4);}
fs.writeFileSync(new URL('./starlight-practice.wav',import.meta.url),buf);
