// Web Worker for moderate on-device thought analysis using
// Transformers.js v3 + HuggingFaceTB/SmolLM2-135M-Instruct (q4 quantized).
// Designed to run on low-end PCs and phones (WASM CPU fallback when no GPU).

import { pipeline, env } from 'https://cdn.jsdelivr.net/npm/@huggingface/transformers@3.5.1/+esm';

env.allowLocalModels = false;
env.useBrowserCache = true;

const MODEL_ID = 'HuggingFaceTB/SmolLM2-360M-Instruct';

let generator = null;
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

async function getGenerator() {
  if (generator) return generator;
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
          detail: 'Initializing local SmolLM2-135M model (WebGPU)...',
        });
        generator = await pipeline('text-generation', MODEL_ID, {
          device: 'webgpu',
          dtype: 'q4',
          progress_callback,
        });
        activeDevice = 'webgpu';
        return generator;
      } catch (_) {
        self.postMessage({
          type: 'stage',
          stage: 'loading',
          detail: 'WebGPU unavailable; using CPU WebAssembly...',
        });
      }
    }

    self.postMessage({
      type: 'stage',
      stage: 'loading',
      detail: 'Loading local SmolLM2-135M model (WebAssembly)...',
    });
    generator = await pipeline('text-generation', MODEL_ID, {
      device: 'wasm',
      dtype: 'q4',
      progress_callback,
    });
    activeDevice = 'wasm';
    return generator;
  })();

  try {
    return await loadPromise;
  } catch (err) {
    loadPromise = null;
    generator = null;
    activeDevice = null;
    throw err;
  }
}

function parseStructuredLines(rawText, title, content) {
  const cleaned = rawText.replace(/```[a-z]*|```/gi, '').trim();

  // If the model happened to output valid JSON, use it.
  const jsonStart = cleaned.indexOf('{');
  const jsonEnd = cleaned.lastIndexOf('}');
  if (jsonStart !== -1 && jsonEnd > jsonStart) {
    try {
      const parsed = JSON.parse(cleaned.slice(jsonStart, jsonEnd + 1));
      if (parsed && typeof parsed === 'object' && parsed.summary) {
        return normalizeSchema(parsed, cleaned, title, content);
      }
    } catch (_) {}
  }

  let thoughtType = 'journal';
  let summary = '';
  const tasks = [];
  const risks = [];
  const keyPoints = [];
  let section = '';

  for (const rawLine of cleaned.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line) continue;

    const upper = line.toUpperCase();
    if (upper.startsWith('TYPE:')) {
      const val = line.slice(5).trim().toLowerCase();
      if (val.includes('task')) thoughtType = 'task';
      else if (val.includes('decision')) thoughtType = 'decision';
      else if (val.includes('project')) thoughtType = 'project';
      else thoughtType = 'journal';
      section = '';
      continue;
    }
    if (upper.startsWith('SUMMARY:')) {
      summary = line.slice(8).trim();
      section = 'summary';
      continue;
    }
    if (upper.startsWith('TASKS:') || upper.startsWith('ACTION')) {
      const inline = line.replace(/^[^:]+:/, '').trim();
      if (inline && inline.toLowerCase() !== 'none') {
        tasks.push({ title: inline.slice(0, 90), description: '', priority: 'medium' });
      }
      section = 'tasks';
      continue;
    }
    if (upper.startsWith('RISKS:')) {
      const inline = line.slice(6).trim();
      if (inline && inline.toLowerCase() !== 'none') risks.push(inline);
      section = 'risks';
      continue;
    }

    const bullet = line.replace(/^[-*•\d.)]+\s*/, '').trim();
    if (!bullet || bullet.toLowerCase() === 'none') continue;

    if (section === 'tasks' || /^[-*•\d]+[.)]\s+/.test(line)) {
      tasks.push({
        title: bullet.slice(0, 90),
        description: '',
        priority: 'medium',
      });
      thoughtType = thoughtType === 'journal' ? 'task' : thoughtType;
    } else if (section === 'risks') {
      risks.push(bullet);
    } else if (!summary) {
      summary = bullet;
    } else {
      keyPoints.push(bullet);
    }
  }

  if (tasks.length > 0 && thoughtType === 'journal') {
    thoughtType = 'task';
  }
  if (!summary) {
    summary = cleaned.slice(0, 240) || 'Analyzed on this device.';
  }

  return normalizeSchema(
    {
      thoughtType,
      titleSuggestion: (title && title.trim()) || summary.slice(0, 60),
      summary,
      keyPoints: keyPoints.slice(0, 4),
      suggestedTasks: tasks,
      possibleProjects: [],
      risks,
    },
    cleaned,
    title,
    content
  );
}

function normalizeSchema(obj, fallbackText, fallbackTitle, fallbackContent) {
  const summary =
    typeof obj.summary === 'string' && obj.summary.trim().length > 0
      ? obj.summary.trim()
      : fallbackText.slice(0, 280) || 'Analyzed on this device.';
  const derivedTitle =
    (typeof obj.titleSuggestion === 'string' && obj.titleSuggestion.trim()) ||
    (typeof obj.title === 'string' && obj.title.trim()) ||
    (typeof fallbackTitle === 'string' && fallbackTitle.trim()) ||
    (typeof fallbackContent === 'string' && fallbackContent.trim().split(/[.!?\n]/)[0].trim().slice(0, 60)) ||
    summary.slice(0, 60) ||
    'Analyzed Thought';
  const thoughtType = ['journal', 'decision', 'task', 'project'].includes(obj.thoughtType)
    ? obj.thoughtType
    : (Array.isArray(obj.suggestedTasks) && obj.suggestedTasks.length > 0 ? 'task' : 'journal');

  const keyPoints = Array.isArray(obj.keyPoints)
    ? obj.keyPoints.filter((x) => typeof x === 'string' && x.trim()).slice(0, 5)
    : [];
  if (!keyPoints.some((k) => k.toLowerCase().includes('type:'))) {
    keyPoints.unshift(`Type: ${thoughtType}`);
  }

  const tags = Array.isArray(obj.tags)
    ? obj.tags.filter((x) => typeof x === 'string' && x.trim()).slice(0, 5)
    : [];
  if (tags.length === 0) {
    tags.push(thoughtType[0].toUpperCase() + thoughtType.slice(1));
  }

  const suggestedTasks = Array.isArray(obj.suggestedTasks)
    ? obj.suggestedTasks
        .filter((t) => t && typeof t.title === 'string' && t.title.trim())
        .slice(0, 6)
        .map((t) => ({
          title: t.title.trim(),
          description: typeof t.description === 'string' ? t.description.trim() : '',
          priority: ['high', 'medium', 'low'].includes(t.priority) ? t.priority : 'medium',
        }))
    : [];

  const rawProjects = Array.isArray(obj.possibleProjects)
    ? obj.possibleProjects
    : (Array.isArray(obj.suggestedProjects) ? obj.suggestedProjects : []);
  const possibleProjects = rawProjects
    .filter((p) => p && typeof (p.title || p.name) === 'string' && (p.title || p.name).trim())
    .slice(0, 3)
    .map((p) => ({
      title: (p.title || p.name).trim(),
      description:
        typeof (p.description || p.objective) === 'string'
          ? (p.description || p.objective).trim()
          : '',
      priority: ['high', 'medium', 'low'].includes(p.priority) ? p.priority : 'medium',
    }));

  const proposedNextAction =
    (typeof obj.proposedNextAction === 'string' && obj.proposedNextAction.trim()) ||
    (suggestedTasks[0] ? suggestedTasks[0].title : 'Review proposed actions and select next steps.');

  return {
    titleSuggestion: derivedTitle,
    summary,
    tags,
    keyPoints,
    detectedGoals: Array.isArray(obj.detectedGoals)
      ? obj.detectedGoals.filter((g) => typeof g === 'string' && g.trim()).slice(0, 4)
      : [],
    possibleProjects,
    suggestedTasks,
    milestones: Array.isArray(obj.milestones)
      ? obj.milestones.filter((m) => typeof m === 'string' && m.trim()).slice(0, 4)
      : [],
    clarifyingQuestions: Array.isArray(obj.clarifyingQuestions)
      ? obj.clarifyingQuestions.filter((q) => typeof q === 'string' && q.trim()).slice(0, 4)
      : [],
    assumptions: Array.isArray(obj.assumptions)
      ? obj.assumptions.filter((a) => typeof a === 'string' && a.trim()).slice(0, 4)
      : [],
    risks: Array.isArray(obj.risks)
      ? obj.risks.filter((r) => typeof r === 'string' && r.trim()).slice(0, 4)
      : [],
    proposedNextAction,
  };
}

self.addEventListener('message', async (event) => {
  const msg = event.data || {};
  const id = msg.id;

  try {
    if (msg.type === 'prepare') {
      await getGenerator();
      self.postMessage({ type: 'prepared', id, device: activeDevice });
      return;
    }

    if (msg.type === 'analyze') {
      const pipe = await getGenerator();
      self.postMessage({
        type: 'stage',
        id,
        stage: 'analyzing',
        detail: `Analyzing on this device (${activeDevice === 'webgpu' ? 'WebGPU' : 'CPU WebAssembly'})...`,
      });

      const messages = [
        {
          role: 'system',
          content:
            'You analyze the user note. Classify it strictly as one of: task, decision, project, or journal. ' +
            'Use task when the user lists things they have to do. Use decision when the user is choosing between options or deciding something. ' +
            'Reply ONLY in this exact format using the user note content:\n' +
            'TYPE: task|decision|project|journal\n' +
            'SUMMARY: 1-2 sentence summary based only on the user note (if decision, evaluate if it is sound and why)\n' +
            'TASKS:\n' +
            '- concrete action item from the note (or none)\n' +
            'RISKS:\n' +
            '- risk or none',
        },
        {
          role: 'user',
          content: `Title: ${msg.title || 'Untitled'}\nNote: ${msg.content || ''}`,
        },
      ];

      const output = await pipe(messages, {
        max_new_tokens: 200,
        temperature: 0.1,
        do_sample: false,
      });

      const generated = output?.[0]?.generated_text?.at(-1)?.content || '';
      const normalized = parseStructuredLines(generated, msg.title, msg.content);
      self.postMessage({
        type: 'result',
        id,
        json: JSON.stringify(normalized),
        device: activeDevice,
      });
      return;
    }

    if (msg.type === 'followup') {
      const pipe = await getGenerator();
      const messages = [
        {
          role: 'system',
          content: 'You are a concise, practical assistant. Answer briefly using only the thought context.',
        },
        {
          role: 'user',
          content: `Thought (${msg.title || 'Untitled'}): ${msg.content || ''}\n\nQuestion: ${msg.question || ''}`,
        },
      ];
      const output = await pipe(messages, {
        max_new_tokens: 180,
        temperature: 0.3,
        do_sample: false,
      });
      const answer = (output?.[0]?.generated_text?.at(-1)?.content || '').trim();
      self.postMessage({
        type: 'result',
        id,
        text: answer,
        device: activeDevice,
      });
    }
  } catch (err) {
    const message = err && err.message ? err.message : String(err || 'Local AI worker error');
    const isNetwork = /fetch|network|failed to load|offline|import/i.test(message);
    self.postMessage({
      type: 'error',
      id,
      code: isNetwork ? 'download_failed' : 'inference_failed',
      message,
    });
  }
});
