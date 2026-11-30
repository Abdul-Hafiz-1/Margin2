// Main-thread bridge for moderate browser-local thought analysis (SmolLM2-135M-Instruct q4).
(function () {
  const MODEL_ID = 'HuggingFaceTB/SmolLM2-360M-Instruct';
  const ESTIMATED_SIZE_MB = 220;
  const READY_KEY = 'margin_smollm2_360m_cached';

  let worker = null;
  let reqId = 0;
  let activeReject = null;

  function hasSupport() {
    return (
      typeof window !== 'undefined' &&
      typeof Worker !== 'undefined' &&
      typeof WebAssembly !== 'undefined'
    );
  }

  async function checkWebGpu() {
    try {
      if (!navigator.gpu) return false;
      return Boolean(await navigator.gpu.requestAdapter());
    } catch (_) {
      return false;
    }
  }

  async function isCached() {
    try {
      if (typeof caches !== 'undefined') {
        const names = await caches.keys();
        for (const n of names) {
          if (n.includes('transformers')) {
            const cache = await caches.open(n);
            const keys = await cache.keys();
            if (keys.some((r) => r.url.includes('SmolLM2-360M-Instruct'))) {
              try { localStorage.setItem(READY_KEY, '1'); } catch (_) {}
              return true;
            }
          }
        }
        try { localStorage.removeItem(READY_KEY); } catch (_) {}
        return false;
      }
      return localStorage.getItem(READY_KEY) === '1';
    } catch (_) {
      return false;
    }
  }

  async function checkCapability() {
    if (!hasSupport()) {
      return JSON.stringify({
        supported: false,
        modelId: MODEL_ID,
        estimatedSizeMb: ESTIMATED_SIZE_MB,
        isCached: false,
        hasWebGpu: false,
        reason: 'Browser lacks Web Worker or WebAssembly support.',
      });
    }
    const [cached, webgpu] = await Promise.all([isCached(), checkWebGpu()]);
    return JSON.stringify({
      supported: true,
      modelId: MODEL_ID,
      estimatedSizeMb: ESTIMATED_SIZE_MB,
      isCached: cached,
      hasWebGpu: webgpu,
      reason: cached
        ? `Offline local AI (${MODEL_ID}) is cached for private analysis.`
        : `Requires a one-time ~${ESTIMATED_SIZE_MB} MB download (${MODEL_ID}, runs on CPU or GPU).`,
    });
  }

  function ensureWorker() {
    if (!worker) {
      worker = new Worker('llm_worker.js', { type: 'module' });
    }
    return worker;
  }

  function runTask(payload, onProgress) {
    return new Promise((resolve, reject) => {
      const w = ensureWorker();
      const id = ++reqId;
      activeReject = reject;

      const onMsg = (ev) => {
        const d = ev.data || {};
        if (d.type === 'progress' || d.type === 'stage') {
          if (typeof onProgress === 'function') {
            onProgress(JSON.stringify({
              stage: d.stage || 'loading',
              loaded: d.loaded || 0,
              total: d.total || 0,
              progress: typeof d.progress === 'number' ? d.progress : null,
              detail: d.detail || null,
            }));
          }
          return;
        }
        if (d.id !== id) return;
        cleanup();
        if (d.type === 'prepared' || d.type === 'result') {
          try { localStorage.setItem(READY_KEY, '1'); } catch (_) {}
          resolve(d);
        } else if (d.type === 'error') {
          reject({ code: d.code || 'inference_failed', message: d.message || 'Local AI error' });
        }
      };

      const onErr = (err) => {
        cleanup();
        if (worker) { worker.terminate(); worker = null; }
        reject({ code: 'worker_failed', message: err?.message || 'Local AI worker failed.' });
      };

      function cleanup() {
        w.removeEventListener('message', onMsg);
        w.removeEventListener('error', onErr);
        if (activeReject === reject) activeReject = null;
      }

      w.addEventListener('message', onMsg);
      w.addEventListener('error', onErr);
      w.postMessage({ ...payload, id });
    });
  }

  async function prepareModel(onProgress) {
    const res = await runTask({ type: 'prepare' }, onProgress);
    return JSON.stringify({ ok: true, device: res.device || 'wasm' });
  }

  async function analyzeThought(title, content, isBlueprint, onProgress) {
    const res = await runTask({ type: 'analyze', title, content, isBlueprint }, onProgress);
    return res.json;
  }

  async function answerFollowUp(title, content, question) {
    const res = await runTask({ type: 'followup', title, content, question });
    return res.text || '';
  }

  function cancel() {
    if (worker) {
      worker.terminate();
      worker = null;
    }
    if (activeReject) {
      const rej = activeReject;
      activeReject = null;
      rej({ code: 'cancelled', message: 'Local analysis cancelled.' });
    }
  }

  window.marginLocalLlm = {
    checkCapability,
    prepareModel,
    analyzeThought,
    answerFollowUp,
    cancel,
  };
})();
