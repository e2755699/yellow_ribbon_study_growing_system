# Widgetbook Hosting — manual release

Task ID: DEVFEST-WB-01. No automatic deployment, no changes to production App, admin site, Firebase rules, Auth or student data.

## Workflow
- Every repository push (except evidence branch) runs Build Widgetbook: pinned Flutter, generate catalog, analyze, test, build web, upload build artifact for 14 days. A failed build cannot deploy.
- Every build summary contains its run ID and a link to manual release. GitHub Actions has no generic manual job button per historical run without Environment reviewer configuration. Use workflow_dispatch with build_run_id instead; it downloads the exact artifact and does not rebuild. Manual deployment is available only after workflow reaches default branch; choose master in Run workflow.
- Open Actions → Widgetbook Build and Manual Deploy → Run workflow → master → enter successful build run ID. Only the manual job publishes; pushes never do. Fork PRs are not accepted as release sources.
- Target project: yellow-ribbon-growing-prod; separate Hosting site: yellow-ribbon-growing-wb; proposed URL https://yellow-ribbon-growing-wb.web.app (not live until verified). Site is created on first manual release if absent. No overwrite of yellow-ribbon-growing-admin or default hosting.
- Reuses existing repository secret FIREBASE_ADMIN_HOSTING_SA, no credentials in artifacts. No new credential or paid plan. Actual permission to create site remains to be tested. If site ID is unavailable or permission missing, fail without selecting another site.
- Build uses existing full gallery; public site and public artifacts must contain only synthetic fixtures and public assets. Static source scan found no direct Firebase initialization in current gallery entry/use cases, but runtime offline isolation and bundled asset review remain necessary. X-Robots-Tag is not access control.
- Online verification checks exact SHA, source run, attempt, index and JS bytes; actual browser sidebar/canvas review is separate.

## Status
Configuration committed to feature branch; not merged, not deployed. GitHub connector cannot configure required reviewers; manual dispatch is the deliberate fail-closed choice. Do not publish if a data/asset audit finds private material. No automatic deployment is authorized.
