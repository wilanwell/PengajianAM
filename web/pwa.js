(() => {
  'use strict';
  const listeners = new Set();
  const state = { ready: false, preparing: false, updateAvailable: false, canInstall: false, installed: window.matchMedia('(display-mode: standalone)').matches, tabActive: false, tabBlocked: false, error: null };
  let registration;
  let installPrompt;
  let reloadRequested = false;
  const current = new URL(window.location.href);
  const initialAuthUrl = current.pathname === '/auth/callback'
    ? current.href
    : current.hash.split('?')[0] === '#/auth/callback'
      ? `${current.origin}/auth/callback?error_code=callback_lost`
      : null;
  if (initialAuthUrl) window.history.replaceState(null, '', '/#/auth/callback');

  const emit = (patch) => {
    Object.assign(state, patch);
    for (const listener of listeners) listener();
  };
  let claimingTab = false;
  function claimTab() {
    if (state.tabActive || claimingTab) return;
    if (!navigator.locks) {
      emit({ tabBlocked: true, error: 'Gunakan browser terkini untuk menyimpan kemajuan dengan selamat.' });
      return;
    }
    claimingTab = true;
    // Hold the lock for this document's lifetime. The browser releases it on
    // close/reload; a second tab must not mount auth or learning controllers.
    void navigator.locks.request('pa-active-learning-tab-v1', { ifAvailable: true }, async (lock) => {
      claimingTab = false;
      if (!lock) { emit({ tabBlocked: true }); return; }
      emit({ tabActive: true, tabBlocked: false });
      await new Promise(() => {});
    }).catch(() => { claimingTab = false; emit({ tabBlocked: true }); });
  }
  const message = (worker, type, timeout = 15000) => new Promise((resolve, reject) => {
    if (!worker) { resolve({ ready: false }); return; }
    const channel = new MessageChannel();
    const timer = setTimeout(() => { channel.port1.close(); reject(new Error('Worker timeout')); }, timeout);
    channel.port1.onmessage = (event) => {
      clearTimeout(timer);
      channel.port1.close();
      resolve(event.data);
    };
    worker.postMessage({ type }, [channel.port2]);
  });
  async function refreshStatus() {
    if (!registration?.active) return;
    try {
      const status = await message(registration.active, 'PWA_STATUS');
      emit({ ready: status.ready === true, preparing: false, updateAvailable: !!registration.waiting });
    } catch (_) {
      emit({ ready: false, preparing: false, error: 'Status offline belum dapat disahkan. Cuba semula ketika online.' });
    }
  }
  async function start() {
    if (!('serviceWorker' in navigator)) {
      emit({ error: 'Browser ini tidak menyokong mod offline. Anda masih boleh belajar ketika online.' });
      return;
    }
    emit({ preparing: true, error: null });
    try {
      registration = await navigator.serviceWorker.register('pwa-worker.js', { scope: './', updateViaCache: 'none' });
      const watch = (worker) => {
        if (!worker) return;
        worker.addEventListener('statechange', () => {
          if (worker.state === 'installed') {
            if (registration.waiting) emit({ updateAvailable: true });
            void refreshStatus();
          } else if (worker.state === 'redundant') {
            emit({ preparing: false, error: 'Muat turun offline tidak lengkap. Semak ruang storan dan cuba semula.' });
          }
        });
      };
      watch(registration.installing);
      registration.addEventListener('updatefound', () => watch(registration.installing));
      navigator.serviceWorker.addEventListener('controllerchange', () => {
        if (reloadRequested) window.location.reload();
        else void refreshStatus();
      });
      if (registration.active) await refreshStatus();
      void navigator.serviceWorker.ready.then(refreshStatus);
    } catch (_) {
      emit({ preparing: false, error: 'Mod offline belum tersedia. Sambungkan Internet dan cuba semula.' });
    }
  }

  window.paBrowser = {
    origin: window.location.origin,
    initialAuthUrl,
    clearAuthUrl() { this.initialAuthUrl = null; },
    stateJson: () => JSON.stringify(state),
    subscribe: (listener) => listeners.add(listener),
    unsubscribe: (listener) => listeners.delete(listener),
    async install() {
      if (!installPrompt) return;
      await installPrompt.prompt();
      await installPrompt.userChoice;
      installPrompt = null;
      emit({ canInstall: false });
    },
    async activateUpdate() {
      if (!registration?.waiting) return;
      try {
        reloadRequested = true;
        const result = await message(registration.waiting, 'PWA_ACTIVATE');
        if (result.blocked) {
          reloadRequested = false;
          emit({ error: 'Tutup tab aplikasi yang lain sebelum memuat semula kemas kini.' });
        }
      } catch (_) {
        reloadRequested = false;
        emit({ error: 'Kemas kini belum dapat diaktifkan. Cuba semula.' });
      }
    },
    async retryOffline() {
      claimTab();
      emit({ error: null, preparing: true });
      if (!registration) { await start(); return; }
      try {
        await registration.update();
        if (!state.ready && registration.active && !registration.waiting) {
          const repaired = await message(registration.active, 'PWA_REPAIR', 120000);
          if (!repaired.ready) throw new Error('Offline repair incomplete');
        }
        await refreshStatus();
      }
      catch (_) { emit({ preparing: false, error: 'Muat turun offline gagal. Sambungkan Internet dan cuba semula.' }); }
    },
    async withGuestLock(action) {
      if (!navigator.locks) throw new Error('Browser ini tidak menyokong simpanan tetamu yang selamat. Gunakan browser terkini.');
      return navigator.locks.request('pa-guest-storage-v1', action);
    },
  };
  window.addEventListener('beforeinstallprompt', (event) => {
    event.preventDefault();
    installPrompt = event;
    emit({ canInstall: true });
  });
  window.addEventListener('appinstalled', () => emit({ installed: true, canInstall: false }));
  window.addEventListener('online', () => void refreshStatus());
  window.addEventListener('pageshow', () => void refreshStatus());
  claimTab();
  void start();
})();
