// Web Worker for genuine on-device English speech-to-text using
// Transformers.js v3 + onnx-community/whisper-tiny.en (WebGPU with WASM fallback).
// All audio processing happens locally in the browser; no audio or transcript
// leaves the device.

import { pipeline, env } from 'https://cdn.jsdelivr.net/npm/@huggingface/transformers@3.5.1/+esm';

env.allowLocalModels = false;
env.useBrowserCache = true;

const MODEL_ID = 'onnx-community/whisper-tiny.en';

let transcriber = null;
let activeDevice = null;
let loadPromise = null;

async function detectWebGpu() {
  try {
    if (typeof navigator === 'undefined' || !navigator.gpu) return false;
    const adapter = await navigator.gpu.requestAdapter();
    return Boolean(adapter);
  } catch (_) {
    return false;
  }
}

async function getTranscriber() {
  if (transcriber) return transcriber;
  if (loadPromise) return loadPromise;

  loadPromise = (async () => {
    const fileTotals = new Map();
    const fileLoaded = new Map();

    const progress_callback = (data) => {
      if (!data) return;
      if (data.status === 'initiate' || data.status === 'download' || data.status === 'progress') {
        const file = data.file || data.name || 'model';
        if (typeof data.total === 'number' && data.total > 0) {
          fileTotals.set(file, data.total);
        }
        if (typeof data.loaded === 'number' && data.loaded >= 0) {
          fileLoaded.set(file, data.loaded);
        }
        let totalBytes = 0;
        let loadedBytes = 0;
        for (const v of fileTotals.values()) totalBytes += v;
        for (const v of fileLoaded.values()) loadedBytes += v;

        self.postMessage({
          type: 'progress',
          stage: 'downloading',
          file,
          loaded: loadedBytes,
          total: totalBytes,
          progress: totalBytes > 0 ? Math.min(100, (loadedBytes / totalBytes) * 100) : null,
        });
      } else if (data.status === 'ready') {
        self.postMessage({
          type: 'progress',
          stage: 'loading',
          file: data.file || MODEL_ID,
          loaded: 0,
          total: 0,
          progress: null,
        });
      }
    };

    const hasWebGpu = await detectWebGpu();
    if (hasWebGpu) {
      try {
        self.postMessage({
          type: 'stage',
          stage: 'loading',
          detail: 'Initializing Whisper model (WebGPU)...',
        });
        transcriber = await pipeline('automatic-speech-recognition', MODEL_ID, {
          device: 'webgpu',
          dtype: {
            encoder_model: 'fp32',
            decoder_model_merged: 'q4',
          },
          progress_callback,
        });
        activeDevice = 'webgpu';
        return transcriber;
      } catch (err) {
        // Fall through to WASM fallback if WebGPU shader/adapter fails.
        self.postMessage({
          type: 'stage',
          stage: 'loading',
          detail: 'WebGPU unavailable; falling back to WebAssembly...',
        });
      }
    }

    self.postMessage({
      type: 'stage',
      stage: 'loading',
      detail: 'Loading Whisper model (WebAssembly)...',
    });
    transcriber = await pipeline('automatic-speech-recognition', MODEL_ID, {
      device: 'wasm',
      dtype: 'q8',
      progress_callback,
    });
    activeDevice = 'wasm';
    return transcriber;
  })();

  try {
    return await loadPromise;
  } catch (err) {
    loadPromise = null;
    transcriber = null;
    activeDevice = null;
    throw err;
  }
}

self.addEventListener('message', async (event) => {
  const msg = event.data || {};
  const id = msg.id;

  try {
    if (msg.type === 'prepare') {
      await getTranscriber();
      self.postMessage({
        type: 'prepared',
        id,
        device: activeDevice,
      });
      return;
    }

    if (msg.type === 'transcribe') {
      const pipe = await getTranscriber();
      self.postMessage({
        type: 'stage',
        id,
        stage: 'transcribing',
        detail: `Transcribing on this device (${activeDevice === 'webgpu' ? 'WebGPU' : 'WebAssembly'})...`,
      });

      const audio = msg.audio;
      if (!(audio instanceof Float32Array) || audio.length === 0) {
        throw new Error('Decoded audio buffer is empty.');
      }

      const result = await pipe(audio, {
        chunk_length_s: 30,
        stride_length_s: 5,
        return_timestamps: false,
      });

      const text = (result && typeof result.text === 'string') ? result.text.trim() : '';
      self.postMessage({
        type: 'result',
        id,
        text,
        device: activeDevice,
      });
    }
  } catch (err) {
    const message = (err && err.message) ? err.message : String(err || 'Unknown worker error');
    const isQuota = /quota|storage|disk|space/i.test(message);
    const isNetwork = /fetch|network|failed to load|offline|import/i.test(message);
    self.postMessage({
      type: 'error',
      id,
      code: isQuota ? 'storage_full' : (isNetwork ? 'download_failed' : 'inference_failed'),
      message,
    });
  }
});
