# Web Prototype Archive (React + Three.js)

## Status
The web client implementation is archived as a **prototype reference**.
It is no longer the primary runtime target for active development.

## Why archived
- Godot migration reached full phase completion and now carries the playable baseline.
- Engine-native workflows in Godot are better aligned with current iteration needs.

## What remains useful from web prototype
- Design intent and feature history for migration traceability.
- Legacy implementation reference for mechanics/audio tuning comparisons.
- Asset/license documentation under `public/assets/LICENSES.md`.

## Backlog intentionally deferred on web path
- Additional web-only polish/performance optimization work.
- New gameplay/content expansion on React/Three.js branch.
- Refactors tied only to Vite/browser runtime constraints.

## Development Rule
- New gameplay features and balancing changes should be authored in `godot/`.
- Web code should only be touched for historical fixes, research, or one-off comparisons.
