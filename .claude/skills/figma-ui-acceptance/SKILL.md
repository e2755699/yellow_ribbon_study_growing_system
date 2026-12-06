---
name: figma-ui-acceptance
description: Implement or revise Flutter UI against a Figma node using the existing Yellow Ribbon Design System, isolated Widgetbook use cases, geometry and screenshot comparison, and AI self-correction.
---

# Figma → Flutter UI acceptance

Read AGENTS.md, CLAUDE.md, docs/design-system.md, docs/design-guideline.md and the existing yellow-ribbon-ipad-ui skill first. This skill extends those contracts; it does not replace them.

## Engineering practices and Definition of Done

1. SystemTheme is the implementation SSOT. Map Figma design intent to existing semantic tokens, theme behavior and production components. Do not copy raw typography, color or radius values into Dart to match a screenshot. Report an unmapped design token as a design-system gap.
2. Prefer composition and extension of existing components over creating new components. Preserve business rules and interactions. Do not implement a look-alike exclusively for Widgetbook.
3. Route/page state and business dependencies flow through the feature Cubit. Keep leaf visual components pure, receiving state-derived data and callbacks. Never introduce Firebase/GetIt into visual components or the preview.
4. Widgetbook must render the same production UI with synthetic data. Inject a mock/fake feature Cubit at the same provider boundary for stateful pages; do not add a Cubit dependency to a pure leaf solely for testing. Reuse the existing ProductPreview/GalleryEnvironment and memory repository. Cover ready, loading, empty and error where applicable.
5. Register production components and use cases per AGENTS.md and run the existing design-system checks.

## Acceptance loop

1. Read the specific Figma node through API/MCP: design context, node geometry, and screenshot. Resolve component/token mapping before writing UI. Cache the reference for the unchanged design revision.
2. Implement UI in the feature branch according to the DoD. Use the exact synthetic fixture represented by the design.
3. Render the production component through the corresponding Widgetbook use case. Fix content viewport width AND height; exclude Widgetbook controls. Match theme, state, locale, font, text scale and device-pixel-ratio/raster scale. Record the configuration and the capture.
4. Compare matching Figma nodes and rendered Flutter bounds in a common viewport-relative logical-pixel coordinate system. Every required x, y, width and height difference must be <= 1 logical px in absolute value. Include relevant gaps/alignment through mapped bounds. An absent mapping, missing measurement or mismatched viewport blocks acceptance. Do not compare physical pixels directly to logical coordinates.
5. Compare Figma and rendered screenshots at the same device dimensions; inspect differences in layout, text, clipping and visual appearance. An equal image size alone is NOT a pass. No pixel-difference percentage is defined yet; report visual discrepancies and the reviewer decision explicitly.
6. If failed, locate the discrepancy and repair production code using existing components/tokens. Re-render the SAME use case and repeat both comparisons without changing the baseline or relaxing criteria. If no progress, an ambiguous mapping, or unavailable evidence prevents verification, report blocked rather than claiming pass.
7. Run regression checks and report baseline reference, fixture, viewport, geometry differences, before/after screenshots, actual commands/results, and any unresolved gaps. Do not claim production readiness from a design or a synthetic test alone.

The geometry tolerance and same-device screenshot condition are user-defined. The operational details above are a reconstructed workflow, not recovered original company code.
