// The JavaScript that runs inside the hidden YouTube Music page: it plays, pauses,
// seeks and reports what is playing. WebBridge.swift talks to it.

import Foundation
import WebKit
import Combine
import QuartzCore

// MARK: - Injected page scripts

extension WebBridge {
    static let injectedJS = #"""
    (() => {
      if (window.__ytmac) return;
      const post = (m) => { try { window.webkit.messageHandlers.ytmac.postMessage(m); } catch (e) {} };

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
      // position are ignored, the app supplies them (window.__ytmacNP), and every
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
          window.__ytmacNP = (o) => {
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
          const dur = v && isFinite(v.duration) && v.duration > 0 ? v.duration : (p.getDuration ? p.getDuration() : 0);
          return {
            ready: true,
            state: adShowing() && v ? (v.paused ? 2 : 1) : p.getPlayerState(),
            ad: adShowing(),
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
        play() { const p = player(); if (p && p.playVideo) p.playVideo(); else { const v = video(); v && v.play(); } },
        pause() { const p = player(); if (p && p.pauseVideo) p.pauseVideo(); else { const v = video(); v && v.pause(); } },
        seek(t) { const p = player(); if (p && p.seekTo) p.seekTo(t, true); else { const v = video(); if (v) v.currentTime = t; } },
        volume(v) { const p = player(); if (p && p.setVolume) { p.setVolume(v); if (v > 0 && p.unMute) p.unMute(); } },
        rate(r) { const v = video(); if (v) v.playbackRate = r; const p = player(); if (p && p.setPlaybackRate) p.setPlaybackRate(r); },
        // Video mode: draw the playing <video>'s frames onto a full-viewport
        // canvas at <html> level. Works regardless of YouTube Music's own page
        // layout, and never navigates or touches the player, so audio continues.
        // Ask YouTube's player for HD. It picks quality from its own on-page size, so
        // give it a full-HD size too (it's never shown — we draw its frames ourselves).
        hd() {
          const p = player(); if (!p) return;
          try { if (p.setSize) p.setSize(1920, 1080); } catch (e) {}
          try { if (p.setPlaybackQualityRange) p.setPlaybackQualityRange('hd1080', 'highres'); } catch (e) {}
          try { if (p.setPlaybackQuality) p.setPlaybackQuality('hd1080'); } catch (e) {}
        },
        // Repeat one: the song restarts from here, a moment before it ends (see below).
        setLoop(on) { window.__ytmacLoop = !!on; },
        // Smooth volume ramp (0–100) over ms, so switching streams never clicks.
        fade(target, ms) {
          const p = player(); if (!p || !p.setVolume) return;
          clearInterval(window.__ytmacFade);
          const from = p.isMuted && p.isMuted() ? 0 : p.getVolume(); const steps = Math.max(1, Math.round(ms / 16)); let i = 0;
          if (target > 0 && p.unMute) p.unMute();
          window.__ytmacFade = setInterval(() => {
            i++; const v = from + (target - from) * (i / steps);
            p.setVolume(Math.round(v));
            if (i >= steps) clearInterval(window.__ytmacFade);
          }, 16);
        },
        videoMode(on) {
          if (on) api.hd();
          let cv = document.getElementById('ytmac-video');
          if (!on) { window.__ytmacVideo = false; if (cv) cv.style.display = 'none'; return; }
          if (!cv) {
            cv = document.createElement('canvas');
            cv.id = 'ytmac-video';
            cv.style.cssText = 'position:fixed;left:0;top:0;width:100vw;height:100vh;z-index:2147483647;background:#000;display:block;pointer-events:none;';
            document.documentElement.appendChild(cv);
          }
          cv.style.display = 'block';
          const ctx = cv.getContext('2d', { alpha: false });
          window.__ytmacVideo = true;
          const gen = (window.__ytmacVideoGen = (window.__ytmacVideoGen || 0) + 1);
          let last = 0;
          const draw = () => {
            if (!window.__ytmacVideo || gen !== window.__ytmacVideoGen) return;
            const v = video();
            const dpr = window.devicePixelRatio || 1;
            const W = Math.round(innerWidth * dpr), H = Math.round(innerHeight * dpr);
            if (cv.width !== W || cv.height !== H) { cv.width = W; cv.height = H; }
            ctx.fillStyle = '#000'; ctx.fillRect(0, 0, W, H);
            if (v && v.videoWidth) {
              const sc = Math.min(W / v.videoWidth, H / v.videoHeight);
              const w = v.videoWidth * sc, h = v.videoHeight * sc;
              ctx.imageSmoothingQuality = 'high';
              ctx.drawImage(v, (W - w) / 2, (H - h) / 2, w, h);
            }
            last = performance.now();
            if (v && v.requestVideoFrameCallback && !v.paused) v.requestVideoFrameCallback(draw);
            else requestAnimationFrame(draw);
          };
          draw();
          // Restart the loop if the <video> element is swapped or frames stop arriving.
          clearInterval(window.__ytmacVideoWatch);
          window.__ytmacVideoWatch = setInterval(() => {
            if (!window.__ytmacVideo) { clearInterval(window.__ytmacVideoWatch); return; }
            if (performance.now() - last > 400) draw();
          }, 300);
        },
      };
      window.__ytmac = api;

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
      ['ended', 'playing', 'pause', 'error', 'waiting'].forEach(relay);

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
        if (window.__ytmacLoop) {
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
    """#

    static let injectedCSSJS = #"""
    (() => {
      const s = document.createElement('style');
      s.textContent = `
        html.ytmac-video ytmusic-player, html.ytmac-video #player.ytmusic-player-page {
          position: fixed !important; inset: 0 !important; width: 100vw !important; height: 100vh !important;
          max-width: none !important; max-height: none !important; margin: 0 !important;
          z-index: 2147483000 !important; background: #000 !important; display: block !important; visibility: visible !important;
        }
        html.ytmac-video #movie_player, html.ytmac-video .html5-video-container, html.ytmac-video video {
          width: 100vw !important; height: 100vh !important; left: 0 !important; top: 0 !important; object-fit: contain !important;
        }
        html.ytmac-video .ytp-chrome-bottom, html.ytmac-video .ytp-chrome-top, html.ytmac-video .ytp-gradient-bottom,
        html.ytmac-video .ytp-gradient-top, html.ytmac-video .ytp-pause-overlay, html.ytmac-video .song-media-controls { display: none !important; }
        html.ytmac-video body { overflow: hidden !important; background: #000 !important; }
        /* Nobody sees this page: skip rendering YouTube's own feed, search page,
           sidebar and top bar (artwork grids etc.) so the hidden page uses less
           memory and CPU. The player itself is untouched. */
        ytmusic-browse-response, ytmusic-search-page, ytmusic-guide-renderer, #guide-wrapper,
        ytmusic-nav-bar, ytmusic-tab-renderer #contents {
          content-visibility: hidden !important; contain-intrinsic-size: 0 0 !important;
        }
      `;
      (document.head || document.documentElement).appendChild(s);
    })();
    """#
}
