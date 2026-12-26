// The Web export builds maps on the main thread. Let the browser play the
// same shots as game/travel/flight.gd while Godot is busy drawing the map.
(() => {
  const style = document.createElement('style');
  style.textContent = `
    #wb-trip{position:fixed;inset:0;z-index:89;overflow:hidden;isolation:isolate;user-select:none;touch-action:none;
      background:linear-gradient(#2771bd,#86e1fc 54%,#ffe3bb 74%,#366596);color:#fff6da;
      font:550 clamp(14px,3.3vmin,28px)/1.08 Fredoka,system-ui,sans-serif;text-shadow:0 .08em .14em #162655}
    #wb-trip .film,#wb-trip img,#wb-trip video{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;
      object-position:44% 50%;pointer-events:none}
    #wb-trip .film{animation:wb-sail 4s ease-in-out infinite alternate}
    #wb-trip .caption{position:absolute;inset:auto 0 0;display:flex;align-items:center;justify-content:space-between;
      padding:12vh 4vw 5.8vh;gap:1em;background:linear-gradient(transparent,#102347c9)}
    #wb-trip .title{font-size:clamp(21px,5.7vmin,58px);font-weight:680;letter-spacing:-.025em}
    #wb-trip .trail{position:absolute;bottom:2.4vh;left:4%;width:92%;height:clamp(3px,.82vh,8px);
      border-radius:16px;overflow:hidden;background:#fff9e859}
    #wb-trip .trail:after{content:'';display:block;width:38%;height:100%;border-radius:inherit;
      background:linear-gradient(90deg,transparent,#ffb558,#fffab7,#ffb558,transparent);
      animation:wb-sun 1.9s ease-in-out infinite}
    @keyframes wb-sail{to{transform:scale(1.042)}}
    @keyframes wb-sun{from{transform:translateX(-100%)}to{transform:translateX(265%)}}
    @media(max-aspect-ratio:1/1){
      #wb-trip img,#wb-trip video{object-position:var(--portrait-focus) center}
      #wb-trip .caption{flex-direction:column;gap:.42em;padding-bottom:6vh;text-align:center}
      #wb-trip .title{font-size:8.2vw}
    }
    @media(prefers-reduced-motion:reduce){#wb-trip .film,#wb-trip .trail:after{animation:none}}
  `;
  document.head.append(style);
  const still = matchMedia('(prefers-reduced-motion: reduce)');
  const shots = new Map();
  let active, layer;

  // Retain the return trip and nearby doors. A small first frame can move
  // immediately, even on a slow connection or when autoplay is disabled.
  function prepare(key) {
    const cached = shots.get(key);
    if (cached) {
      prepareVideo(key, cached);
      return;
    }
    if (shots.size >= 3) {
      for (const [id, shot] of shots) {
        if (shot === active || id === 'town') continue;
        shots.delete(id);
        shot.request.abort();
        if (shot.url) URL.revokeObjectURL(shot.url);
        shot.video.removeAttribute('src');
        shot.video.load();
        break;
      }
    }
    const poster = new Image();
    poster.alt = '';
    poster.src = './travel/' + key + '.webp';
    poster.decode().catch(() => {});
    const video = document.createElement('video');
    video.playsInline = video.muted = video.loop = true;
    video.preload = 'auto';
    video.poster = poster.src;
    video.disablePictureInPicture = true;
    const request = new AbortController();
    const shot = {poster, video, request};
    shots.set(key, shot);
    prepareVideo(key, shot);
  }

  function prepareVideo(key, shot) {
    const {video, request} = shot;
    if (still.matches || shot.loading || video.src) return;
    const path = './travel/' + key + '.mp4';
    if (location.protocol === 'file:') {
      video.src = path;
      return;
    }
    // The game server needn't implement media range requests.
    shot.loading = true;
    fetch(path, {signal:request.signal}).then(response => {
      if (response.ok) return response.blob();
    }).then(blob => {
      if (!blob || request.signal.aborted) return;
      video.src = shot.url = URL.createObjectURL(blob);
      if (active === shot) play(shot);
    }).catch(() => {
      // Leave the poster visible. A later visit can retry the download.
    }).finally(() => { shot.loading = false; });
  }

  function play(shot) {
    if (!still.matches && shot.video.src) {
      shot.video.play().catch(() => {});
    }
  }

  function begin(key, title) {
    finish();
    prepare(key);
    active = shots.get(key);
    layer = document.createElement('div');
    layer.id = 'wb-trip';
    layer.setAttribute('role','status');
    layer.innerHTML = '<div class="film"></div><div class="caption"><span class="title"></span>' +
      '<span>Loading&hellip;</span><div class="trail"></div></div>';
    layer.querySelector('.title').textContent = title;
    const film = layer.querySelector('.film');
    // The greeting shots place the bear to the left of the shop or companion.
    // Keep these crop points in sync with game/travel/screen.gd.
    let focus = '38%';
    if (['plane','skyhill','academy','snowbell'].includes(key)) focus = '50%';
    if (['town','ferry','skate','dive'].includes(key)) focus = '42%';
    film.style.setProperty('--portrait-focus', focus);
    // Both the player and target need to stay in frame on portrait phones.
    if (key === 'paint') {
      active.poster.style.objectPosition = active.video.style.objectPosition = '52% center';
    }
    film.append(active.poster);
    if (!still.matches) film.append(active.video);
    document.body.append(layer);
    play(active);
  }

  function finish() {
    if (!layer) return;
    const {video} = active;
    layer.remove();
    layer = active = null;
    video.pause();
    if (video.readyState) video.currentTime = 0;
  }

  still.addEventListener('change', () => {
    if (still.matches && active) {
      active.video.pause();
      active.video.remove();
    }
  });

  window.WillowbrookTravel = {prepare, begin, finish};
})();
