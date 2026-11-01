# Greenfield (provisional name)

A single Flutter application: premium OpenSubsonic music player for
Android, Linux, Windows, and Web (iOS/macOS open door). Greenfield build
— the old `Dino` / `dino-desktop` apps are behavioral references only,
not code bases to port from.

## Status

- **Spec: FINAL v1.0 (frozen 2026-11-01)** — `docs/tech-spec.md` is the
  contract for the incremental build (M0–M9) and the one-by-one manual
  test plan.
- **UI: owner-approved** — `docs/ui-mockups/index.html` is the interactive
  mockup that was reviewed (live-switchable theming); the frames in it are
  the spec.
- Versioning: `0.0.x` until cut-over at M9, then `1.0.0`.

## Docs

- `docs/tech-spec.md` — full technical specification.
- `docs/ui-mockups/index.html` — frozen UI mockup (design reference).

## Open items (tracked in spec §Open items, closed during M0)

- Final naming (app / repo / `dino://` scheme / client names) — settles
  with the Lyra server project.
- Android package IDs (dev vs release) + deep-link rule.
- Icon set, mobile visualizer (M1 spike), macOS source-build check.
