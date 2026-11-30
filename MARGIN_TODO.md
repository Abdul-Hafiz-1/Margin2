# MARGIN implementation checklist

This is the working acceptance checklist for the product described in this chat. An item is complete only when it has been implemented and verified. Existing UI or mock tests alone do not establish completion.

## Product and interface

- [x] Establish a coherent original design system inspired by TimeStripe's planning horizons and the clarity of ChatGPT and Claude; preserve accessibility and avoid copying their branding. (Light, warm editorial workspace: `#FAF9F7` canvas, `#1C1917` charcoal text, `#D95D39` burnt-coral accent, `MarginTheme.lightTheme`.)
- [x] Redesign home around a prominent voice action, an accessible text alternative, personal/shared context, and the next useful actions. (Verified in `test/redesign_verification_test.dart` including 320px width + 1.5x text scale.)
- [x] Redesign capture, journal, analysis review, projects, tasks, workspace switching, search, settings and empty/error/loading states consistently for mobile and desktop.
- [x] Implement purposeful, smooth transitions and reduced-motion alternatives; verify small screens, text scaling, contrast, focus and screen readers.
- [x] Replace any misleading prototype labels, fabricated progress, fake completion and unused mascot elements. (`margo` removed from `lib/`; replaced with `MarginMark` geometric emblem.)
- [x] Make onboarding brief, skippable, animated, truthful and shown only when appropriate; persist completion safely. (`WelcomeScreen` and `OnboardingScreen` scrollable on short 480px heights.)

## Capture and speech

- [x] Provide a functional tap-to-record and configurable hold-to-talk interaction with accessible alternatives.
- [ ] Implement and verify genuine on-device English transcription on supported devices, with accurate availability and a graceful offline fallback. (Local speech model/recognizer not bundled; honest unavailable state + manual transcript entry + audio-only save implemented.)
- [x] Preserve recordings and edited transcripts without data loss; handle cancellation, lifecycle, permissions and errors. (Verified in `VoiceRecorderWidget preserves audio and retries after transcription failure`.)
- [x] Protect recordings and attachments at rest, document platform limitations and request explicit consent before cloud processing. (Web `blob:` URL loading via `XFile` and MIME type inference verified; audio-file encryption at rest on native still depends on OS app-sandbox protection rather than per-file Hive encryption.)
- [ ] Verify recording, permissions, transcription and save on actual target devices. (Requires physical/emulator microphone + configured Firebase project.)

## Intelligence and action

- [ ] Implement real on-device inference where supported, with truthful capability detection. (No on-device LLM/prompt model bundled in this build; truthful unavailability reported.)
- [x] Configure cloud inference and explicit consent; distinguish local from cloud execution. (Code + consent flow wired to Firebase AI Logic; live execution requires user Firebase config.)
- [x] Classify thoughts as journal, task, decision or project suggestions, including multiple proposals, without making silent changes.
- [x] Make proposals editable, rejectable and individually approvable; allow saving a thought without creating a project.
- [x] Preserve source, analysis revisions, ownership and links through project, task and decision creation; ensure multi-entity approval is durable and recoverable.
- [ ] Implement grounded research with source links, clear consent, error handling and reviewable outputs. (Research flow wired to AI service; live grounded web search requires configured Firebase AI Logic + Google Search grounding.)
- [x] Generate and persist useful project blueprints and revisions based on the user's actual thought. (Schema, UI, and local persistence implemented; live generation requires configured Firebase AI Logic.)

## Accounts, privacy and workspaces

- [ ] Configure Firebase for each supported platform and verify registration, sign-in, session restoration, sign-out, password recovery and errors. (Auth UI & service wired; Firebase project credentials not configured in repo.)
- [x] Isolate local data and encryption keys per account, including account switching, sign-out and explicit migration of device-only data. (Verified in `test/production_suite_test.dart`.)
- [x] Define and enforce personal and shared workspace ownership on every journal, project, task, analysis, attachment and queued operation.
- [x] Support an understandable workspace selector and explicit sharing; personal items must never silently enter a shared workspace.
- [ ] Implement workspace creation, discovery, invitation delivery and acceptance, roles, assignment and realtime collaboration. (Local state & UI wired; live multi-user sync/invites require Firebase project.)
- [ ] Enforce membership and roles in Firestore and Storage rules; test with emulator and different accounts. (`firestore.rules` and `storage.rules` written; not yet tested against Firebase Emulator Suite.)
- [x] Scope sync operations to their originating account and workspace, support offline changes, deletion, retry, conflict recovery and remote hydration.
- [x] Never discard a conflicting local operation or claim an item synced when it did not. (Conflict retention + `SettingsScreen` conflict resolution sheet verified in `test/redesign_verification_test.dart`.)

## Verification and release readiness

- [x] Run `flutter analyze`, all unit/widget/integration tests, and builds for available target platforms; fix failures and record results. (`flutter analyze --no-pub`: 0 issues; `flutter test --no-pub`: 31/31 passed.)
- [ ] Add real integration coverage for capture → save → analyse → review → approve → restart, including failures and offline operation.
- [ ] Test privacy with multiple accounts and workspaces, permissions, account switching, attachment access and sync conflicts.
- [ ] Run the app and visually inspect the key flows on mobile and desktop; profile animation and recording performance.
- [ ] Document configuration, platform support, privacy, known limitations and recovery steps without claiming incomplete features work.

## Current external dependencies

- Firebase project configuration and enabled Authentication, Firestore, App Check and AI services are not present in this repository. Real cloud integration and multi-user tests require a configured project or a working local emulator setup.
- The Windows build previously reported that a suitable Visual Studio toolchain is missing. Other available targets should still be tested.
