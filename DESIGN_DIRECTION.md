# MARGIN design direction

MARGIN is a calm, voice-first thought workspace. It connects quick capture and AI review with actionable tasks and longer-term projects. TimeStripe informs the relationship between near-term work and goals; ChatGPT and Claude inform the clarity of input and long-form reading. The visual identity and interactions remain MARGIN's own.

The canvas is graphite, reading surfaces are opaque, and violet marks primary actions. Mint, coral and blue communicate state or context. Translucent material is reserved for floating navigation and sheets. Typography, spacing and dividers provide hierarchy; motion reinforces real state changes and respects reduced-motion settings.

## Screen map

Home → voice or text capture → saved thought → AI review → selected tasks, decisions or project → project details and blueprint. Journal and search provide return paths to the source thought. Tasks and planning horizons provide execution views. Shared workspaces, account and privacy controls are accessible through navigation and settings.

New thoughts default to a personal destination. Shared destinations require deliberate selection and must not be represented as private. Cloud processing requires consent. UI must reflect actual availability, persistence, permissions and sync state.

The current product tokens live in `lib/theme`, and reusable layout and surface components live in `lib/shared/components/margin_ui.dart`. Device testing and Firebase-backed flows are still needed before the redesign can be considered complete.
