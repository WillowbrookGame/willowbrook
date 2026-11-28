// Touch owns one captured pointer. Mouse hover keeps the original cabinet feel.
export function bindPaddlePointer(canvas, move, signal) {
  let finger = null;
  let paused = false;
  const doc = canvas.ownerDocument;
  const win = doc.defaultView;
  const opts = {signal, passive: false};

  function release(event) {
    if (finger === null || (event && event.pointerId !== finger)) return;
    const id = finger;
    finger = null;
    if (canvas.hasPointerCapture(id)) canvas.releasePointerCapture(id);
  }

  canvas.addEventListener('pointerdown', event => {
    if (paused || finger !== null) return;
    if (event.pointerType === 'mouse') {
      if (event.button === 0) move(event);
      return;
    }
    if (!event.isPrimary) return;
    canvas.setPointerCapture(event.pointerId);
    finger = event.pointerId;
    event.preventDefault();
    move(event);
  }, opts);
  canvas.addEventListener('pointermove', event => {
    if (paused) return;
    if (finger !== null && event.pointerId === finger) {
      event.preventDefault();
      move(event);
    } else if (finger === null && event.pointerType === 'mouse') {
      move(event);
    }
  }, opts);
  for (const event of ['pointerup', 'pointercancel', 'lostpointercapture']) {
    canvas.addEventListener(event, release, opts);
  }
  win.addEventListener('blur', () => release(), {signal});
  doc.addEventListener('visibilitychange', () => {
    if (doc.hidden) release();
  }, {signal});
  signal.addEventListener('abort', () => release(), {once: true});

  return {pause(value) {
    paused = value;
    if (paused) release();
  }};
}
