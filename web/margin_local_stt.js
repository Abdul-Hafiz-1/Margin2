// Main-thread bridge for browser-local Whisper speech-to-text.
// Decodes recorded browser audio blobs to 16kHz mono Float32Array via Web Audio
// and runs inference inside whisper_worker.js without blocking the UI.

(function () {
  const MODEL_ID = 'onnx-community/whisper-tiny.en';
  const ESTIMATED_SIZE_MB = 75;
  const READY_STORAGE_KEY = 'margin_whisper_tiny_en_cached';

  let worker = null;
  let requestCounter = 0;
  let activeReject = null;

  function hasCoreBrowserSupport() {
    return (
      typeof window !== 'undefined' &&
      typeof Worker !== 'undefined' &&
      typeof WebAssembly !== 'undefined' &&
      typeof (window.AudioContext || window.webkitAudioContext) !== 'undefined'
    );
  }

  async function checkWebGpuSupport() {
    try {
      if (!navigator.gpu) return false;
      const adapter = await navigator.gpu.requestAdapter();
      return Boolean(adapter);
    } catch (_) {
      return false;
    }
  }

  async function isModelCachedInBrowser() {
    try {
      if (typeof caches !== 'undefined') {
        const cacheNames = await caches.keys();
        for (const name of cacheNames) {
          if (name.includes('transformers')) {
            const cache = await caches.open(name);
            const keys = await cache.keys();
            const hasModel = keys.some((req) => req.url.includes('whisper-tiny.en'));
            if (hasModel) {
              try {
                localStorage.setItem(READY_STORAGE_KEY, '1');
              } catch (_) {}
              return true;
            }
          }
        }
        // Cache was evicted or never populated.
        try {
          localStorage.removeItem(READY_STORAGE_KEY);
        } catch (_) {}
        return false;
      }
      return localStorage.getItem(READY_STORAGE_KEY) === '1';
    } catch (_) {
      return false;
    }
  }

  async function checkCapability() {
    if (!hasCoreBrowserSupport()) {
      return JSON.stringify({
        supported: false,
        modelId: MODEL_ID,
        estimatedSizeMb: ESTIMATED_SIZE_MB,
        isCached: false,
        hasWebGpu: false,
        reason: 'This browser lacks Web Worker, WebAssembly, or Web Audio support required for on-device transcription.',
      });
    }

    const [isCached, hasWebGpu] = await Promise.all([
      isModelCachedInBrowser(),
      checkWebGpuSupport(),
    ]);

    return JSON.stringify({
      supported: true,
      modelId: MODEL_ID,
      estimatedSizeMb: ESTIMATED_SIZE_MB,
      isCached,
      hasWebGpu,
      reason: isCached
        ? 'Offline English Whisper model is cached in this browser.'
        : 'Requires a one-time ~75 MB Whisper Tiny English model download (cached locally for offline use).',
    });
  }

  async function decodeAudioBlobTo16kMono(blobUrl) {
    let response;
    try {
      response = await fetch(blobUrl);
    } catch (err) {
      throw { code: 'no_recording', message: 'Could not read the recorded browser audio.' };
    }
    const arrayBuffer = await response.arrayBuffer();
    if (!arrayBuffer || arrayBuffer.byteLength === 0) {
      throw { code: 'no_recording', message: 'Recorded audio is empty (0 bytes).' };
    }

    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    const audioCtx = new AudioCtx({ sampleRate: 16000 });
    try {
      const decoded = await audioCtx.decodeAudioData(arrayBuffer);
      const targetSampleRate = 16000;
      const targetLength = Math.max(1, Math.ceil(decoded.duration * targetSampleRate));

      if (decoded.sampleRate === targetSampleRate && decoded.numberOfChannels === 1) {
        return decoded.getChannelData(0).slice();
      }

      const offlineCtx = new OfflineAudioContext(1, targetLength, targetSampleRate);
      const source = offlineCtx.createBufferSource();
      source.buffer = decoded;
      source.connect(offlineCtx.destination);
      source.start(0);
      const rendered = await offlineCtx.startRendering();
      return rendered.getChannelData(0).slice();
    } catch (err) {
      throw {
        code: 'decode_failed',
        message: 'Could not decode the recorded audio format for local transcription.',
      };
    } finally {
      try {
        await audioCtx.close();
      } catch (_) {}
    }
  }

  function ensureWorker() {
    if (!worker) {
      worker = new Worker('whisper_worker.js', { type: 'module' });
    }
    return worker;
  }

  function runWorkerTask(payload, transferables, onProgress) {
    return new Promise((resolve, reject) => {
      const w = ensureWorker();
      const id = ++requestCounter;
      activeReject = reject;

      const handleMessage = (event) => {
        const data = event.data || {};
        if (data.type === 'progress' || data.type === 'stage') {
          if (typeof onProgress === 'function') {
            onProgress(JSON.stringify({
              stage: data.stage || 'loading',
              file: data.file || null,
              loaded: data.loaded || 0,
              total: data.total || 0,
              progress: typeof data.progress === 'number' ? data.progress : null,
              detail: data.detail || null,
            }));
          }
          return;
        }
        if (data.id !== id) return;

        cleanup();
        if (data.type === 'prepared' || data.type === 'result') {
          try {
            localStorage.setItem(READY_STORAGE_KEY, '1');
          } catch (_) {}
          resolve(data);
        } else if (data.type === 'error') {
          reject({ code: data.code || 'inference_failed', message: data.message || 'Transcription failed.' });
        }
      };

      const handleError = (err) => {
        cleanup();
        if (worker) {
          worker.terminate();
          worker = null;
        }
        reject({
          code: 'worker_failed',
          message: (err && err.message) ? err.message : 'Local speech worker failed to initialize.',
        });
      };

      function cleanup() {
        w.removeEventListener('message', handleMessage);
        w.removeEventListener('error', handleError);
        if (activeReject === reject) activeReject = null;
      }

      w.addEventListener('message', handleMessage);
      w.addEventListener('error', handleError);
      w.postMessage({ ...payload, id }, transferables || []);
    });
  }

  async function prepareModel(onProgress) {
    if (!hasCoreBrowserSupport()) {
      throw new Error('Browser does not support Web Workers or WebAssembly.');
    }
    const res = await runWorkerTask({ type: 'prepare' }, [], onProgress);
    return JSON.stringify({ ok: true, device: res.device || 'wasm' });
  }

  async function transcribeBlob(blobUrl, onProgress) {
    if (!hasCoreBrowserSupport()) {
      throw new Error('Browser does not support on-device transcription.');
    }
    if (typeof onProgress === 'function') {
      onProgress(JSON.stringify({
        stage: 'decoding',
        detail: 'Decoding recorded audio on this device...',
      }));
    }
    const audio = await decodeAudioBlobTo16kMono(blobUrl);
    const res = await runWorkerTask(
      { type: 'transcribe', audio },
      [audio.buffer],
      onProgress
    );
    return JSON.stringify({
      text: res.text || '',
      device: res.device || 'wasm',
    });
  }

  function cancel() {
    if (worker) {
      worker.terminate();
      worker = null;
    }
    if (activeReject) {
      const rej = activeReject;
      activeReject = null;
      rej({ code: 'cancelled', message: 'Transcription was cancelled.' });
    }
  }

  window.marginLocalStt = {
    checkCapability,
    prepareModel,
    transcribeBlob,
    cancel,
  };
})();
