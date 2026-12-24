// Runs inside the hidden YouTube Music page: plays, pauses, seeks and reports back.
// It is the same script the Mac app uses (Sources/Encore/Core/PlayerScript.swift).
(() => {
  // This also runs on Google's sign-in pages, where it must do nothing.
  if (location.host !== 'music.youtube.com' || window.__encore) return;

  // The page never talks to the app. It leaves messages here, and the app collects
  // them a few times a second (see read() below and player_page.rs).
  let messages = [];
  const post = (m) => { messages.push(m); if (messages.length > 100) messages.shift(); };

  // The page is never "visible" to the user, so pretend it is: avoids
  // background throttling and the "Video paused. Continue watching?" prompt.
  try {
    Object.defineProperty(document, 'hidden', { get: () => false, configurable: true });
    Object.defineProperty(document, 'visibilityState', { get: () => 'visible', configurable: true });
    document.addEventListener('visibilitychange', e => e.stopImmediatePropagation(), true);
  } catch (e) {}

  // One Now Playing entry, owned by the app. WebKit publishes this page's Media
  // Session to Control Center whatever we do, so instead of adding a second
  // entry natively, take the session over: YouTube's own metadata, buttons and
  // position are ignored, the app supplies them (window.__encoreNP), and every
  // button is routed to the app's queue.
  try {
    const ms = navigator.mediaSession;
    if (ms && window.MediaSession) {
      const P = MediaSession.prototype;
      const mdSet = Object.getOwnPropertyDescriptor(P, 'metadata').set;
      const psSet = Object.getOwnPropertyDescriptor(P, 'playbackState').set;
      const setHandler = P.setActionHandler.bind(ms);
      const setPos = P.setPositionState ? P.setPositionState.bind(ms) : null;
      let md = null, ps = 'none';
      Object.defineProperty(ms, 'metadata', { get: () => md, set: () => {}, configurable: true });
      Object.defineProperty(ms, 'playbackState', { get: () => ps, set: () => {}, configurable: true });
      ms.setActionHandler = () => {};
      ms.setPositionState = () => {};
      const route = (action) => (d) => post({ type: 'remote', action, seekTime: d && d.seekTime });
      for (const a of ['play', 'pause', 'stop', 'previoustrack', 'nexttrack', 'seekto']) {
        try { setHandler(a, route(a)); } catch (e) {}
      }
      for (const a of ['seekforward', 'seekbackward']) { try { setHandler(a, null); } catch (e) {} }
      window.__encoreNP = (o) => {
        try {
          if (o.meta !== undefined) {
            md = o.meta ? new MediaMetadata({ title: o.meta.title, artist: o.meta.artist, album: o.meta.album || '',
                                              artwork: o.meta.art ? [{ src: o.meta.art, sizes: '544x544' }] : [] }) : null;
            mdSet.call(ms, md);
          }
          if (o.state) { ps = o.state; psSet.call(ms, ps); }
          if (o.pos && setPos && o.pos.duration > 0) {
            setPos({ duration: o.pos.duration, position: Math.max(0, Math.min(o.pos.position, o.pos.duration)), playbackRate: o.pos.rate || 1 });
          }
        } catch (e) {}
      };
    }
  } catch (e) {}
  setInterval(() => {
    window._lact = Date.now();
    const dlg = document.querySelector('ytmusic-you-there-renderer');
    if (dlg && dlg.offsetParent !== null) {
      const b = dlg.querySelector('button, yt-button-renderer, #button');
      post({ type: 'youthere', clicked: !!b });
      if (b) b.click();
      const p = document.querySelector('#movie_player');
      if (p && p.playVideo) p.playVideo();
    }
  }, 2000);

  const player = () => document.querySelector('#movie_player');
  const video = () => document.querySelector('video');
  let expected = null;      // videoId the native side asked for
  let lastId = null;

  const api = {
    state() {
      const p = player(); const v = video();
      if (!p || !p.getPlayerState) return { ready: false };
      let d = {}; try { d = p.getVideoData() || {}; } catch (e) {}
      // Why YouTube won't play this song, for example "LOGIN_REQUIRED". "OK" when it will.
      let status = 'OK'; try { status = p.getPlayerResponse().playabilityStatus.status; } catch (e) {}
      const dur = v && isFinite(v.duration) && v.duration > 0 ? v.duration : (p.getDuration ? p.getDuration() : 0);
      return {
        ready: true,
        // During an ad the player's own state says nothing useful.
        state: adShowing() && v ? (v.paused ? 2 : 1) : p.getPlayerState(),
        ad: adShowing(),
        problem: status === 'OK' ? null : status,
        time: v ? v.currentTime : p.getCurrentTime(),
        duration: dur || 0,
        videoId: d.video_id || null,
        volume: p.getVolume ? p.getVolume() : 100,
        muted: p.isMuted ? p.isMuted() : false,
        rate: v ? v.playbackRate : 1,
        hasVideo: !!(v && v.videoWidth > 0),
      };
    },
    load(id, playlistId, start) {
      expected = id;
      const p = player();
      if (p && p.loadVideoById) {
        try {
          p.loadVideoById({ videoId: id, startSeconds: start || 0 });
          return 'api';
        } catch (e) {}
      }
      location.href = '/watch?v=' + encodeURIComponent(id) + (playlistId ? '&list=' + encodeURIComponent(playlistId) : '');
      return 'nav';
    },
    // The title, artist and cover for the system's media overlay.
    nowPlaying(meta) { if (window.__encoreNP) window.__encoreNP({ meta }); },
    play() { const p = player(); if (p && p.playVideo) p.playVideo(); else { const v = video(); v && v.play(); } },
    pause() { const p = player(); if (p && p.pauseVideo) p.pauseVideo(); else { const v = video(); v && v.pause(); } },
    seek(t) { const p = player(); if (p && p.seekTo) p.seekTo(t, true); else { const v = video(); if (v) v.currentTime = t; } },
    volume(v) { const p = player(); if (p && p.setVolume) { p.setVolume(v); if (v > 0 && p.unMute) p.unMute(); } },
    rate(r) { const v = video(); if (v) v.playbackRate = r; const p = player(); if (p && p.setPlaybackRate) p.setPlaybackRate(r); },
    // Repeat one: the song restarts from here, a moment before it ends (see below).
    setLoop(on) { window.__encoreLoop = !!on; },
    // Hands the app the player's state and everything that happened since last time.
    read() {
      const get = (k) => window.ytcfg && ytcfg.get ? ytcfg.get(k) : null;
      const out = messages; messages = [];
      return JSON.stringify({
        player: api.state(),
        events: out,
        client: get('INNERTUBE_CLIENT_VERSION') ? {
          version: get('INNERTUBE_CLIENT_VERSION'), visitor: get('VISITOR_DATA'), language: get('HL'), country: get('GL'),
          signedIn: !!get('LOGGED_IN'), pageId: get('DELEGATED_SESSION_ID'), userAgent: navigator.userAgent,
        } : null,
      });
    },
  };
  window.__encore = api;

  // Media events don't bubble, but they do reach capture listeners.
  // While YouTube plays an ad (free accounts), the media element is the ad: its
  // ending or failing says nothing about the song, so those aren't reported.
  const adShowing = () => !!document.querySelector('#movie_player.ad-showing, #movie_player.ad-interrupting');
  const relay = (type) => document.addEventListener(type, (e) => {
    if (!(e.target instanceof HTMLMediaElement)) return;
    if ((type === 'ended' || type === 'error') && adShowing()) return;
    let id = null; try { id = player().getVideoData().video_id; } catch (x) {}
    post({ type, videoId: id, expected, time: e.target.currentTime, duration: e.target.duration });
  }, true);
  ['ended', 'playing', 'pause', 'error'].forEach(relay);

  // Keeps the system's media overlay (the one the media keys show) up to date.
  for (const type of ['playing', 'pause', 'seeked']) {
    document.addEventListener(type, (e) => {
      const v = e.target;
      if (!(v instanceof HTMLMediaElement) || !window.__encoreNP) return;
      window.__encoreNP({
        state: v.paused ? 'paused' : 'playing',
        pos: { duration: isFinite(v.duration) ? v.duration : 0, position: v.currentTime, rate: v.playbackRate },
      });
    }, true);
  }

  // Song endings are handled a moment before the media element actually ends, so
  // YouTube's own autoplay never gets to start a different song first:
  //  - repeat one: jump straight back to the start (a gapless loop);
  //  - otherwise: tell the app now, so it loads the next song itself.
  let endSentFor = null;
  const endNow = (v) => {
    if (adShowing()) return;
    // Only the song itself: its length must match the one the player reports.
    const p0 = player();
    if (p0 && p0.getDuration) { const pd = p0.getDuration(); if (pd > 0 && Math.abs(pd - v.duration) > 3) return; }
    if (window.__encoreLoop) {
      const p = player();
      if (p && p.seekTo) p.seekTo(0, true); else v.currentTime = 0;
      return;
    }
    let id = null; try { id = player().getVideoData().video_id; } catch (x) {}
    if (endSentFor === id) return;
    endSentFor = id;
    post({ type: 'ended', videoId: id, expected, time: v.currentTime, duration: v.duration });
  };
  document.addEventListener('timeupdate', (e) => {
    const v = e.target; if (!(v instanceof HTMLMediaElement)) return;
    const d = v.duration, t = v.currentTime;
    if (!isFinite(d) || d < 3) return;
    if (d - t > 0.35) { endSentFor = null; return; }
    endNow(v);
  }, true);


  setInterval(() => {
    let id = null; try { id = player().getVideoData().video_id; } catch (x) {}
    if (id && id !== lastId) { lastId = id; post({ type: 'videochange', videoId: id, expected }); }
  }, 500);

  const boot = setInterval(() => {
    if (window.ytcfg && document.querySelector('#movie_player')) { clearInterval(boot); post({ type: 'boot' }); }
  }, 300);
})();
