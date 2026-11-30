# MARGIN

> **"Think freely. Make things happen."**  
> An offline-first, privacy-first **thought-to-action workspace** built with Flutter. Speak or write unstructured thoughts, transcribe and analyse them **on your own device first**, review every suggestion before anything changes, and turn chosen ideas into checkable tasks, decisions, and projects.

[![Flutter](https://img.shields.io/badge/Flutter-3.47.7-02569B.svg)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.13.5-0175C2.svg)](https://dart.dev)
[![Local AI](https://img.shields.io/badge/On--Device%20AI-Whisper%20%2B%20SmolLM2-D95D39.svg)](#on-device-ai--speech)
[![License](https://img.shields.io/badge/License-Apache%202.0-green.svg)](LICENSE)

---

## Why MARGIN?

Most AI note apps silently upload your thoughts and auto-create clutter. MARGIN keeps you in control:

1. **Capture naturally** — **Speak** or **Write** a thought without picking a folder, title, or category first. Everything defaults to **Personal**.
2. **On-device speech-to-text** — Your English voice note is transcribed locally in the browser using **Whisper Tiny English** (`onnx-community/whisper-tiny.en`) inside a background Web Worker.
3. **On-device thought analysis first** — A lightweight **SmolLM2-360M-Instruct** (`q4`) model runs locally on CPU (WebAssembly) or GPU (WebGPU) to classify the note (`journal`, `decision`, `task`, or `project`), extract checkable tasks, and surface risks—without sending private thoughts to any server.
4. **Review before anything changes** — Edit the summary, toggle individual tasks, choose a project or shared workspace, and confirm only what you want saved.
5. **Optional Cloud AI when you ask for it** — On any saved thought, project, or team space, explicitly tap **Analyze with Cloud AI** or **Summarize project / space** to use **Firebase AI Logic** (`gemini-3.8-flash`) for deeper plans, decision evaluation, and concrete CLI/workflow steps.

---

## Visual Direction

MARGIN uses a **light, warm editorial workspace** designed for comfortable long-form thinking and reading:

- **Warm Neutral Canvas**: `#FAF9F7` canvas, `#FFFFFF` / `#F3EFE8` surface layers, `#E5DFD5` hairline borders.
- **High-Contrast Ink**: `#1C1917` charcoal primary text, `#57534E` secondary text.
- **Deliberate Accent**: `#D95D39` burnt-coral for primary actions and active selection.
- **Semantic Status**: `#1F7A5A` (success / on-device), `#2563EB` (cloud / shared), `#B45309` (warning), `#C53030` (error).
- **Typography**: `Fraunces` for editorial headings and `Inter` for body text, tasks, and controls.

---

## On-Device AI & Speech

Both local models run inside dedicated ES-module Web Workers in `web/` via `@huggingface/transformers` (`v3.5.1`) and are cached in your browser's `CacheStorage` for offline use after a one-time download:

| Capability | Model | Download Size | Runtime |
| --- | --- | --- | --- |
| **English Speech-to-Text** | `onnx-community/whisper-tiny.en` | ~75 MB (one-time) | WebGPU with WebAssembly (`q8`) fallback (`web/whisper_worker.js`) |
| **Local Thought Analysis** | `HuggingFaceTB/SmolLM2-360M-Instruct` | ~220 MB (one-time) | WebGPU or CPU WebAssembly (`q4`) (`web/llm_worker.js`) |

> **Privacy guarantee**: After the one-time model download, both transcription and local analysis work **offline** with zero audio or thought uploads. Cloud AI is never used as a silent fallback.

---

## Quick Start (Easy Local Setup)

### 1. Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) `3.47.7` or newer
- Dart SDK `3.13.5` or newer (included with Flutter)
- Microsoft Edge or Google Chrome (for the Web app with on-device Whisper & SmolLM2)

### 2. Clone & Run

```powershell
git clone https://github.com/Abdul-Hafiz-1/Margin2.git
cd Margin2

flutter pub get
flutter run -d edge
```

*(Prefer Chrome? Use `flutter run -d chrome`.)*

### 3. Try On-Device Voice & AI

1. Step through the short onboarding (**Get started** → **Skip**) or open **Settings & sync** in the sidebar.
2. Under **AI & privacy**, download the offline models once:
   - **Download offline model (~75 MB)** for English speech-to-text.
   - **Download local AI (~220 MB)** for on-device thought analysis.
3. Click **Speak** on Home, record a thought, click **Finish**, edit the transcript if needed, and click **Save & analyse**.

### 4. Run Tests

```powershell
flutter analyze --no-pub
flutter test --no-pub
```

---

## Optional: Enable Firebase (Cloud AI, Auth & Workspace Sync)

MARGIN works offline-first out of the box without Firebase. Follow these steps only if you want **Analyze with Cloud AI**, **Email/Password accounts**, **shared team workspaces**, and **cloud sync**:

### 1. Install & Run FlutterFire CLI

```powershell
# 1. Install & sign in to Firebase CLI
npm install -g firebase-tools
firebase login

# 2. Install FlutterFire CLI
dart pub global activate flutterfire_cli

# 3. (Windows) Ensure Dart pub cache bin is in PATH for this terminal
$env:PATH += ";$env:LOCALAPPDATA\Pub\Cache\bin"

# 4. Generate lib/firebase_options.dart for your Firebase project
flutterfire configure
```

### 2. Enable Services in the Firebase Console

Under **Build** in your Firebase project:

1. **AI Logic** → **Get started** → Enable **Gemini Developer API**.
2. **Authentication** → **Get started** → Enable **Email/Password**.
3. **Firestore Database** → **Create database** → Deploy `firestore.rules`.
4. **Storage** → **Get started** → Deploy `storage.rules`.

```powershell
firebase deploy --only firestore:rules,storage
```

### 3. Optional Build-Time Flags (`--dart-define`)

Defaults are defined in `lib/core/config/firebase_runtime_config.dart`:

```powershell
flutter run -d edge `
  --dart-define=FIREBASE_AI_MODEL=gemini-3.8-flash `
  --dart-define=FIREBASE_USE_VERTEX_AI=false `
  --dart-define=ENABLE_FIREBASE_SYNC=true
```

---

## Platform Support & Limitations

| Platform | Local Workspace & Encrypted DB | On-Device STT & Local LLM | Cloud AI & Workspace Sync |
| --- | --- | --- | --- |
| **Web (Edge / Chrome)** | Yes (Hive + IndexedDB) | Yes (`whisper-tiny.en` + `SmolLM2-360M` in Web Workers) | Yes (with Firebase configured) |
| **Android / iOS / Desktop** | Yes (Hive + AES-256 key in secure storage) | Requires native runner (`com.margin.app/local_ai`); reports unavailable honestly if not present | Yes (with Firebase configured) |

> **Storage note**: Database records (thoughts, tasks, projects, analyses) are encrypted locally via Hive + secure storage. Raw audio recordings are stored in app or browser storage rather than per-file Hive encryption.

---

## Project Structure

```text
lib/
├── app/                     # Responsive shell (desktop sidebar, mobile bottom nav, shortcuts)
├── core/
│   ├── ai/                  # LocalInferenceProvider, CloudInferenceProvider, schema validator, web LLM bridge
│   ├── config/              # FirebaseRuntimeConfig (--dart-define flags & init)
│   ├── models/              # JournalEntry, Project, TaskItem, Decision, AnalysisResult, SyncOperation
│   ├── repositories/        # Repository interfaces + encrypted Hive local implementations
│   └── services/            # AudioCaptureService, LocalSttBridge, InferenceService, SyncEngine, WorkspaceService
├── features/
│   ├── home/                # Voice-first Home dashboard
│   ├── intelligence/        # AIAnalysisScreen, AIInsightsScreen, ProjectBlueprintScreen
│   ├── journal/             # ThoughtCaptureScreen, JournalScreen, SavedEntryScreen
│   ├── onboarding/          # Splash, Welcome, Onboarding, Permissions, Auth
│   ├── projects/            # ProjectsScreen, ProjectDetailScreen (with Summarize project)
│   ├── settings/            # Offline model downloads, AI consent, sync conflicts
│   ├── tasks/               # TasksScreen (checkable tasks) & PrioritiesScreen
│   └── teams/               # TeamsScreen (with Summarize space) & InviteMembersSheet
├── shared/components/       # VoiceRecorderWidget, MarginUI primitives, MarginMark
└── theme/                   # Warm editorial colors, typography, spacing
web/
├── whisper_worker.js        # Background Web Worker for Whisper Tiny English
├── margin_local_stt.js      # Web Audio 16kHz mono decoder + Whisper bridge
├── llm_worker.js            # Background Web Worker for SmolLM2-360M-Instruct (q4)
└── margin_local_llm.js      # Local LLM bridge
```

---

## License

This project is licensed under the Apache License 2.0 — see the [LICENSE](LICENSE) file for details.
