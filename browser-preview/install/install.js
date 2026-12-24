// Each server installs from its own origin. Only the browser can offer installation.
(() => {
  const button = document.getElementById('install-game');
  const standalone = matchMedia('(display-mode: standalone)');
  const host = document.getElementById('game-server');
  host.textContent = location.host;
  host.hidden = !standalone.matches;
  let offer;
  window.addEventListener('beforeinstallprompt', event => {
    if (standalone.matches) return;
    event.preventDefault();
    offer = event;
    button.hidden = false;
  });
  function clearOffer() {
    offer = null;
    button.hidden = true;
  }
  window.addEventListener('appinstalled', clearOffer);
  button.addEventListener('click', async () => {
    if (!offer) return;
    const prompt = offer;
    clearOffer();
    try { await prompt.prompt(); }
    catch { /* A dismissed or expired offer must never block play. */ }
  });

  // Give a first installation a short chance to cache the initial download.
  // Registration failures, disabled storage and older browsers can still play.
  if (!window.isSecureContext || !('serviceWorker' in navigator)) return;
  const worker = navigator.serviceWorker;
  const registration = worker.register('./willowbrook-worker.js', {updateViaCache:'none'});
  if (!worker.controller) {
    // ready can resolve before clients.claim() takes control of this page.
    window.willowbrookCacheReady = new Promise(resolve => {
      const finish = () => {
        clearTimeout(timer);
        worker.removeEventListener('controllerchange', finish);
        resolve();
      };
      const timer = setTimeout(finish, 1200);
      worker.addEventListener('controllerchange', finish);
      registration.catch(finish);
    });
  } else registration.catch(() => {});
})();
