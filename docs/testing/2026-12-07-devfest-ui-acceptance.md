# DevFest UI acceptance — DEVFEST-UI-01

Status: implementation in feature branch, not accepted; no deployment.

## User-confirmed principles
- Engineering Practices: SystemTheme is implementation SSOT. Composition before creation; Cubit state boundary and mock injection.
- DoD: actual production widgets and Widgetbook use cases. Isolated synthetic fixtures. Preserve original introduce-widgetbook skill: real sidebar/canvas verification, not just logs.
- Quality Gate: ±1 logical px for mapped geometry; same device size for screenshot.
- Self-Verification: verify, repair production code, re-render, verify; don't alter baseline to get a pass.

## Scope and autonomous decisions
Ready reference: [Figma 6:10](https://www.figma.com/design/c8GvBS1jdZdCLtUNP5nVgt?node-id=6-10), 1024×768, caramel Light, synthetic historyFixture. Cached actual Figma PNG and metadata. Initial ready geometry scope is five nodes; incomplete mapping of daily record 6:46 is explicitly blocked. Keep existing shared headers, icons and full record details; first production change is wide two-column summary, narrow column. Do not change business calculations, route behavior, master, Firebase, release or actual student data. Existing original advisory vs new enforced gate are distinct.

## Acceptance cases
- Ready 1024×768 displays 80.0% provisional attendance and 12/10/8 fixture; actual bounds measured, ±1 inclusive. 1.01 fails.
- Loading, Empty, Error use the same production view with mock Cubit; actual state must render.
- Same viewport and DPR recorded; baseline Figma PNG is evidence, not an implementation asset.
- Missing nodes or visual evidence cannot pass. Test-runner success is not acceptance.
- Verify responsive portrait and split, actual browser sidebar selections and canvas captures, font and theme, all visible node mappings, then repair/retest. Full Figma implementation and autonomous correction not complete.

## Run
From widgetbook_gallery after resolving the pinned Flutter SDK and dependencies:
```sh
flutter analyze
DEVFEST_CAPTURE=1 flutter test test/devfest_history_acceptance_test.dart
flutter run -d chrome -t lib/main.dart
```
For PowerShell set `$env:DEVFEST_CAPTURE='1'` before running tests. Artifacts under build/devfest-evidence; test screenshots use Flutter test fonts and are not proof of visual parity. Actual Widgetbook sidebar and browser canvas not yet verified.

## Evidence
No local Flutter/Dart SDK and git clone blocked by DNS in this execution environment. Source review and actual Figma metadata/screenshot completed; Flutter analyze, tests, browser and E2E remain unverified. Do not mark accepted before results.
