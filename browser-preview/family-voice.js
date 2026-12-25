// SPDX-License-Identifier: MIT
(() => {
  const root = document.createElement('section');
  root.id = 'family-voice';
  root.hidden = true;
  root.setAttribute('aria-label','Family voice');
  document.body.append(root);
  const status = document.createElement('span');
  status.setAttribute('role','status');
  const people = document.createElement('div');
  people.className='voice-people';
  people.setAttribute('aria-label','People in voice');
  const audio = document.createElement('div');
  audio.hidden = true;
  const button = (label, fn) => {
    const item=document.createElement('button');
    item.type='button'; item.textContent=label;
    item.addEventListener('click',fn);
    root.append(item); return item;
  };
  const joinButton=button('Join Voice',join);
  const muteButton=button('Mute Mic',toggle);
  const leaveButton=button('Leave Voice',()=>stop('',true));
  const hearButton=button('Enable Sound',()=>room?.startAudio().catch(()=>{}));
  root.append(status,people,audio);
  for(const event of ['pointerdown','pointerup','keydown','keyup']){
    root.addEventListener(event,e=>e.stopPropagation());
  }
  let command, sdkPromise, available=false, room=null, phase='idle', generation=0;
  let muted=true, micPending=false, timer=0, lastAck=0, deadline=0;
  let feedback='';
  const silenced=new Set();
  const attached=new Map();
  function draw(){
    root.hidden=!available;
    const joined=phase==='joined';
    joinButton.hidden=joined||phase==='joining';
    muteButton.hidden=!joined; leaveButton.hidden=phase==='idle';
    hearButton.hidden=!joined||room?.canPlaybackAudio!==false;
    muteButton.textContent=muted?'Unmute Mic':'Mute Mic';
    muteButton.disabled=micPending;
    status.textContent=phase==='joining'?'Joining voice…':joined?(muted?'Mic muted':'Mic on'):feedback;
    status.dataset.live=String(joined&&!muted);
    people.hidden=!joined;
  }
  function roster(){
    if(!room)return;
    const existing=new Map([...people.children].map(b=>[b.dataset.trackUser,b]));
    const speakers=new Set(room.activeSpeakers.map(p=>p.identity));
    const participants=[...room.remoteParticipants.values()];
    for(const peer of participants){
      let row=existing.get(peer.identity);
      if(!row){
        row=document.createElement('button');
        row.type='button';
        row.dataset.trackUser=peer.identity;
        row.addEventListener('click',()=>{
          if(silenced.has(peer.identity))silenced.delete(peer.identity);else silenced.add(peer.identity);
          for(const v of attached.values())if(v.identity===peer.identity)v.element.muted=silenced.has(peer.identity);
          // Look up the current publications, including a republished mic.
          const current=room?.remoteParticipants.get(peer.identity);
          if(current)for(const pub of current.audioTrackPublications.values()){
            pub.setSubscribed(!silenced.has(peer.identity));
          }
          roster();
        });
        people.append(row);
      }
      const name=peer.name||'Player';
      row.textContent=name+(silenced.has(peer.identity)?' (muted)':speakers.has(peer.identity)?' (talking)':'');
      row.setAttribute('aria-label',(silenced.has(peer.identity)?'Unmute ':'Mute ')+name);
      row.setAttribute('aria-pressed',String(silenced.has(peer.identity)));
      existing.delete(peer.identity);
    }
    for(const row of existing.values())row.remove();
  }
  function sdk(){
    if(window.LivekitClient)return Promise.resolve(window.LivekitClient);
    if(!sdkPromise)sdkPromise=new Promise((resolve,reject)=>{
      const script=document.createElement('script');
      script.src='./voice-sdk/2.26.2/livekit-client.umd.min.js';
      script.onload=()=>window.LivekitClient?resolve(window.LivekitClient):reject(Error('Voice SDK'));
      script.onerror=()=>{script.remove();reject(Error('Voice SDK'));};
      document.head.append(script);
    }).catch(error=>{sdkPromise=null;throw error;});
    return sdkPromise;
  }
  function send(action){
    try{if(!command)return false;return command(action)!==false;}catch{return false;}
  }
  function stop(message='',notify=false){
    const previous=room;
    ++generation; phase='idle'; room=null; muted=true; micPending=false;
    clearInterval(timer); deadline=0;
    if(previous){
      for(const pub of previous.localParticipant.audioTrackPublications.values())pub.track?.stop();
      previous.disconnect(true).catch(()=>{});
    }
    for(const {track,element} of attached.values()){track.detach(element);element.remove();}
    attached.clear(); silenced.clear(); people.replaceChildren();
    if(notify)send('leave');
    feedback=message;
    draw();
  }
  function join(){
    if(!available||phase!=='idle')return;
    if(!window.isSecureContext||!navigator.mediaDevices?.getUserMedia){
      feedback='Voice needs a secure browser connection and microphone permission.';draw();return;
    }
    phase='joining'; lastAck=Date.now(); deadline=lastAck+18000;
    const gen=++generation;
    draw();
    timer=setInterval(()=>{
      if(gen!==generation)return;
      if((phase==='joining'&&Date.now()>deadline)||Date.now()-lastAck>16000){
        stop('Voice disconnected. You can join again.',true);return;
      }
      if(phase==='joined'&&!send('keep'))stop('Voice disconnected. You can join again.',true);
    },4000);
    if(!send('join'))stop('Voice is unavailable. You can keep playing.');
  }
  async function credential(url,token){
    if(!available||phase!=='joining'||room)return;
    const gen=generation;
    let next;
    try{
      const LK=await sdk();
      if(gen!==generation)return;
      next=new LK.Room({disconnectOnPageLeave:true, publishDefaults:{stopMicTrackOnMute:true,dtx:true},
        audioCaptureDefaults:{echoCancellation:true,noiseSuppression:true,autoGainControl:true,channelCount:1}});
      room=next;
      const events=LK.RoomEvent;
      next.on(events.TrackPublished,(pub,peer)=>{
        if(room===next&&pub.kind==='audio'&&silenced.has(peer.identity))pub.setSubscribed(false);
      });
      next.on(events.TrackSubscribed,(track,pub,peer)=>{
        if(room!==next||track.kind!=='audio')return;
        // A subscription may finish after a local mute.
        if(silenced.has(peer.identity)){pub.setSubscribed(false);return;}
        const element=track.attach();
        element.muted=silenced.has(peer.identity);
        attached.set(pub.trackSid,{track,element,identity:peer.identity});
        audio.append(element);
      });
      next.on(events.TrackUnsubscribed,(track,pub)=>{
        const item=attached.get(pub.trackSid);
        if(item?.track===track){track.detach(item.element);item.element.remove();attached.delete(pub.trackSid);}
      });
      for(const event of [events.ParticipantConnected,events.ParticipantDisconnected,events.ActiveSpeakersChanged])next.on(event,()=>{if(room===next)roster();});
      next.on(events.AudioPlaybackStatusChanged,()=>{if(room===next)draw();});
      next.on(events.Reconnecting,()=>{if(room===next)stop('Voice connection lost. Join again when ready.',true);});
      next.on(events.Disconnected,()=>{if(room===next)stop('Voice ended. You can join again.',true);});
      await next.connect(url,token);
      if(gen!==generation){await next.disconnect(true);return;}
      lastAck=Date.now();
      phase='joined';
      muted=true;
      roster();draw();
      if(!document.hidden)await toggle();
      if(gen===generation&&!send('keep'))stop('Voice disconnected. You can join again.',true);
    }catch{
      if(gen===generation)stop('Could not join voice. You can keep playing.',true);
    }
  }
  async function toggle(){
    if(!room||phase!=='joined'||micPending)return;
    const current=room, gen=generation, enable=muted;
    micPending=true;draw();
    try{
      await current.localParticipant.setMicrophoneEnabled(enable);
      if(gen!==generation){
        for(const pub of current.localParticipant.audioTrackPublications.values())pub.track?.stop();
        await current.disconnect(true);
        return;
      }
      if(enable&&document.hidden){
        await current.localParticipant.setMicrophoneEnabled(false);
        muted=true;
      }else muted=!enable;
      feedback='';
    }catch{
      if(gen===generation)stop('Microphone unavailable. Check your browser permissions and rejoin.',true);
    }finally{
      if(gen===generation){micPending=false;draw();}
    }
  }
  document.addEventListener('visibilitychange',()=>{if(document.hidden&&phase==='joined'&&!muted)void toggle();});
  window.addEventListener('pagehide',()=>stop('',true));
  window.WillowbrookFamilyVoice={
    bind(callback){command=callback;},
    setAvailable(value){
      available=value===true;
      if(!available)stop();
      else{draw();sdk().catch(()=>{});}
    },
    receive(packet){
      let m;try{m=JSON.parse(packet);}catch{return;}
      if(m.action==='availability'){this.setAvailable(m.available);return;}
      if(m.action==='credential')void credential(m.url,m.token);
      else if(m.action==='ok')lastAck=Date.now();
      else if(m.action==='stop')stop(m.text);
    }
  };
  draw();
})();
