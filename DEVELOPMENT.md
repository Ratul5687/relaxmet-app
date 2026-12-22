# RelaxMet — Development Status

Last updated: 2026-12-21

## TALIMET-verified target architecture (2026-12-21)

Public deployment inspection verifies that TALIMET uses Firebase Hosting and a Vite-built React SPA in project `talimet-bd`, live Cloud Firestore reads, an email/password login UI backed by the Firebase Auth SDK, a Firebase Storage upload integration for payment proofs, and FCM browser/mobile notification integration. Its notification admin calls the Cloudflare Worker `talimet-notify.ewasaolie.workers.dev` and queues Firestore notification documents for Worker delivery. No Cloudflare Pages deployment, custom domain, Firebase Cloud Functions endpoint, or public GitHub workflow was verified. Those items, the account plan, DNS records, Worker source/secrets, and scheduled triggers remain unverified without authorized account access.

RelaxMet therefore keeps its existing Firebase Hosting `website` target as the public host, matching TALIMET rather than introducing Cloudflare Pages. The separate admin/doctor portal and mobile web Hosting targets remain unchanged. RelaxMet continues to use its independent `monerbondhu-wellness` project, database, users, and credentials; no TALIMET data or configuration is copied. The earlier local Pages-only build files were removed before any commit or deployment.

FCM cannot be marked replicated yet: RelaxMet currently has Firestore/browser notifications but no device-token registration or push service worker, and its callable Function records notification requests only. A RelaxMet-owned Worker must be implemented and inspected separately rather than pointing any client at TALIMET's Worker. Storage remains uninitialized; current Firebase rules require Blaze for a new default bucket, so no billing change is made. Live account inspection remains blocked by expired Firebase CLI credentials and the absence of an authorized Cloudflare CLI session.

## Doctor booking platform (2026-12-21)
Status vocabulary used below: **verified** = exercised by tests or a live check from this machine; **implemented** = code complete but not provable here; **demo only** = example data, not a real record; **blocked** = cannot run from this machine.

- **Backend contract (implemented, rules NOT deployed).** `backend/firebase/firestore.rules` now defines the appointment lifecycle (`PAYMENT_PENDING` … `REFUNDED`), the admin and doctor transition matrices, the atomic slot reservation handshake, doctor-owned availability slots, the `notifications` inbox and doctor audit writes. The new file is committed but **not released**, because the production rules push needs explicit owner approval. Until it is released, the new booking/approval flow will be rejected by the live rules.
- **Public website (verified).** `https://monerbondhu-wellness-web.web.app/doctors` and `/account` return `200` and render with no console error. Doctor cards come from `professionals` where `verificationStatus=verified && verified=true && isPublic=true`; the three bundled profiles are **demo only** and their booking buttons are disabled. Booking requires a patient sign-in, publishes `PAYMENT_RECEIVED` + the manual transaction reference, and reserves the slot in the same Firestore transaction. `/account` has sign-in/up, own appointments with status timeline and cancel, the in-app notification centre with unread badge, mark-as-read, browser notifications while the tab is open, and a doctor profile request form that writes a pending, non-public profile.
- **Admin console (implemented).** New "Appointments board" (review queue, approve, reject, cancel, complete, refund, reschedule, audit + notification batch) and "Doctors" page (verify/reject/activate, fee & experience, consultation methods, linked account UID, availability slots) plus doctor detection that routes a non-admin account with a `professionals` document to the doctor portal instead of denying access.
- **Doctor portal (implemented).** Same Flutter deployment: own appointments only, confirm or change the consultation time with a patient notification, cancel, publish/hide/delete own availability slots, in-app notifications. Patient contact details are only visible for that doctor's own appointments.
- **Mobile app (implemented, tests verified).** `RemoteAppointmentRequest` writes the new contract, a contact field was added, and booking now creates the appointment and reserves the slot in one transaction. `flutter test` passes (86 tests); the app was not rebuilt or republished.
- **Payments (demo only).** Manual reference + admin verification; no gateway, no card data, no automatic charge, no fake success. Notifications are the Firestore inbox plus local/browser notifications while a tab is open — **there is no FCM push and no service worker subscription**.
- **Blocked here.** `firestore.googleapis.com` and `identitytoolkit.googleapis.com` are unreachable from this machine, so no live sign-in, booking, approval or notification delivery could be executed end to end. Creating the three test accounts (patient, doctor, super admin) also requires that access.

## Content, SEO and CI (2026-12-21)
- Added four original Bengali articles (morning routine, fear of judgement, note-making, five-minute breathing) with English bodies, and two original PDF resources (morning checklist, weekly review) plus four categories. Live seed now carries 10 articles, 6 resources and 9 categories; the new PDFs return `200 application/pdf`.
- Article pages render from the seed and set a per-article canonical URL and `og:url`; `sitemap.xml` now lists the 10 article URLs beside the 11 static pages (21 total), all in clean-URL form. `robots.txt` keeps `/assets/seed/` out of crawlers.
- `.github/workflows/deploy-hosting.yml` rebuilds the public static pages, demo PDFs and Flutter admin bundle, then deploys the existing `hosting:website,hosting:admin` targets. This is RelaxMet's existing GitHub Actions workflow, not a claimed copy of TALIMET's unverified private workflow. Required repository secrets are listed at the top of the file.
- Local checkpoint commits exist (`6f378fa`, `320c72d`) on `main`; the repository has **no remote yet**, so nothing was pushed and the workflow has not run.
- `.gitignore` now excludes all of `backups/`, `.screenshots/`, APK/AAB files and local credential formats. Older local Git history still contains tracked backup JSON/rules snapshots; publish through a clean orphan branch as instructed in the final handoff, never with `git push --all` or `--tags`.
- Accessibility and cache pass: list pages carry a screen-reader-only `h2` before the card grid, the footer uses `h3` instead of jumping to `h4`, and heading order is now 1→2→3 on every page. Hosting now sends `Cache-Control: no-cache` for HTML, clean URLs and `/assets/**` (assets revalidate with ETags), while `/assets/files/**` keeps a one-day cache. Before this, `assets/**` was cached for an hour, so a fresh deploy could look broken in returning browsers. `website/tools/serve.mjs` had a real bug — it re-joined an already absolute path, so clean URLs always 404'd locally; it now mirrors Firebase `cleanUrls`.
- Verifying the live DOM in the existing browser session was inconclusive because it still holds pre-fix cached assets; the deployed files were verified over HTTP instead.


## Workspace layout

- `mobile/`: Flutter mobile app (Android + web), package `monerbondhu_wellness`
- `admin/`: separate Flutter web admin dashboard with Firebase Auth, role-aware Firestore management and validated Storage uploads
- `backend/firebase/`: Firebase hosting configuration, Firestore/Storage rules and Cloud Functions; current source includes changes not deployed to production
- `.github/workflows/flutter-android.yml`: APK build workflow for GitHub Actions
- `scripts/dev-env.ps1`: portable Flutter/Pub environment for PowerShell
- `scripts/deploy-firebase.ps1`: Firebase preflight, build and deploy script
- `website/`: public Bengali-first inspiration/knowledge/resource website (static, no build step, Firestore-backed)
- `scripts/sync-website-hosting.ps1`: copies `website/` into `backend/firebase/website` for the `hosting:website` target

## Implemented in the mobile app

Five-tab shell: Home, Mood, Audio, Saved, Profile.

1. **Language and onboarding** — Bengali/English selection, three-page onboarding with skip.
2. **Device-only accounts** — registration, login, guest mode, salted HMAC-SHA256 password hashing in secure storage, session restore, sign-out, account deletion. Explicitly not cloud authentication.
3. **Account module** — profile header and initials, display-name editing, settings, four notification preferences, language switch, privacy notes, premium shell.
4. **Mood tracker** — daily 1–5 check-in with optional note, one entry per day, streak, 7-day average, 30-day distribution, 7-day bar chart, history list, clear-history confirmation.
5. **Audio** — three generated demo ambient WAV soundscapes, catalog with categories, real `audioplayers` adapter behind an abstraction with a fake for tests, play/pause/seek/skip 15s, favourites and recently played persisted locally, library with search and filters, player screen, mini player.
6. **AI emotional companion (offline guide)** — chat screen reachable from the Home card, bilingual rule-based supportive replies for stress, loneliness, sleep, study/work, relationships, sadness, anger and self-worth, suggestion prompts, local-only history (bounded to 200 messages) with clear-chat confirmation. Bengali and English imminent-danger phrases are detected before anything else and return fixed emergency guidance (999, Kaan Pete Roi, tell a trusted person) plus a persistent crisis card with a call action. The UI states plainly that it is not a real AI, therapist, or diagnostic tool.
7. **Breathing and grounding** — four guided activities (box breathing, calm breathing, 4–7–8, 5-4-3-2-1 grounding) with a timer-driven phase engine, animated breathing circle, pause/resume, restart, cycle and step progress, completion screen, and locally stored session history with total minutes, streak, and per-activity counts. Safety copy tells users to stop on breathlessness, chest pain, or dizziness.
8. **Doctor directory and appointment requests** — real-time verified/public doctor profiles, photos/videos, fees and availability. Users can select a slot and submit a pending request after Firebase anonymous sign-in; no price or confirmation is client-controlled.
9. **Pharmacy demo** — six-item demo catalogue (no prescription medicine, no prices or stock), local cart with quantities, explicit demo-order confirmation, and order history stored only on the device. Every screen states that nothing is sent to a pharmacy and no dosing advice is given.
10. **Premium screen** — real active plans and prices from Firestore; subscription/payment remains disabled until a real provider is approved. Nothing is charged.
11. **Real-time public content** — Firestore listeners, validated parsing, local last-valid cache, retry/error states and offline reconnection for doctors, slots, free audio, plans, wellness activities, banners, FAQs and public app settings. Ordinary content changes do not require an APK release after this one-time Firebase integration.
12. **Admin dashboard** — separate responsive Flutter web app with Email/Password login, reset, persistent sessions, live role revocation, logout, role-aware editors, real aggregate counts, secure media upload/rollback and atomic audit logging. Private mood, journal and AI conversations are not exposed.
13. **Saved hub** — the Saved tab now lists favourited audio (playable directly) and recent completed breathing/grounding sessions from the same local data, with honest empty states instead of a permanent placeholder.

Verification: all 86 mobile unit/widget/navigation/accessibility/synchronization tests and all 13 admin tests pass; `flutter analyze` reports no errors or warnings in either project (only info-level notices in mobile). Both web release builds succeed with the real public Firebase web configuration supplied through dart defines.

## Firebase deployment status

Project: `monerbondhu-wellness`.

### Deployed and verified

- Mobile web app is live at **https://monerbondhu-wellness.web.app**. As of 2026-12-20 the live deployment still serves the previous build (`main.dart.js` = 3,559,020 bytes). The redesigned UI is built and staged in `backend/firebase/public` (`main.dart.js` = 3,663,934 bytes) but has **not** been published.
- Firestore security rules compiled and deployed successfully. `firestore.indexes.json` also deployed successfully.
- Hosting serves `backend/firebase/public`, a copy of `mobile/build/web`, with an SPA rewrite and security headers. Firebase requires the Hosting directory to be inside `backend/firebase`.
- `backend/firebase/.firebaserc` points to `monerbondhu-wellness`.
- Cloud Functions dependencies were installed with `npm ci`, and TypeScript was rebuilt successfully with `npm run build`.

### Backend configuration

- `backend/firebase/firestore.rules` — role-gated access (`superAdmin`, `supportAdmin`, `contentAdmin`, `professionalVerifier`, `pharmacyAdmin`). Private companion conversations and mood entries are owner-only; no admin role can read them. Orders, prices, subscriptions, medicines and audit logs are written only by trusted functions.
- `backend/firebase/storage.rules` — owner-scoped uploads for profile images, professional credentials, prescriptions and pharmacy licences; type and size limits enforced.
- `backend/firebase/functions/` — TypeScript callable functions for administration, professional review, catalogue management, subscriptions, settings, notifications, prescriptions and orders.

### Admin synchronization and production security status

- Firebase Hosting now has separate `app` and `admin` targets. The admin target uses `backend/firebase/admin` and the intended site ID `monerbondhu-wellness-admin`; deploying `hosting:admin` would not overwrite the mobile web app. That Firebase admin site has not been created or deployed. The public Trae Admin login is live and browser-verified at `https://37qvh0z8m9mskg3jabk.traesite.cn` (site `37qvh0z8m9mskg3jabk`, deployment `dep_6b27ace642c49afaa2abb146`). Its Node 20 server provides security headers, gzip and SPA routing; a loader fallback compiles fetched WASM bytes when the gateway-decorated MIME prevents streaming compilation. Production role reads and anonymous denials are verified; interactive sign-in awaits the owner's password reset.
- Firestore and Storage source rules now support active `adminUsers/{uid}` role documents in addition to legacy custom claims. An existing role document takes precedence so deactivation revokes access without waiting for token expiry.
- Firestore rules add verified/public professional reads, public published content queries, availability slots, audio, premium plans, wellness activities, banners, FAQs, public app settings, payment records and role-aware administration. Content writes require an atomic audit-log batch. These Firestore rules are **live**; Storage rules remain source-only because Storage is uninitialized.
- Public app media belongs under `public-content/`; private credentials, prescriptions and profile images remain on separate restricted prefixes. Storage itself is still not initialized.
- `scripts/deploy-firebase.ps1` now deploys only `hosting:admin` by default. Production rules/indexes/Storage and Cloud Functions require separate explicit switches.
- Cloud Functions compile successfully after adding role-document enforcement and commit-before-claims role synchronization. All **10/10** Firestore and Storage emulator security tests pass, including normal-user profile/appointment access, admin role enforcement, unauthorized appointment-status rejection and professional-credential deletion protection.
- Production Firestore ruleset `da8d2ef2-b74d-4d3e-bf53-52661ad7198c` was deployed and read-back hash verified. The previous rules, candidates and existing indexes are backed up under `backups/security-production-pre-superadmin-20261220_1840`. Eight required composite indexes are still missing because the service account lacks index-create permission.

### Remaining cloud setup

1. Firebase Storage is not initialized in the console, so Storage rules are not deployed yet. Initialize it at `https://console.firebase.google.com/project/monerbondhu-wellness/storage`; choosing its location is permanent.
2. The project is on the Spark plan. Upgrade to Blaze before deploying Cloud Functions.
3. Email/Password Authentication is enabled. Enable Anonymous Authentication for pending appointment requests; existing device accounts remain local.
4. The first super-admin Auth user, active role document, custom claims and audit record are created and verified. A password-reset email was sent; the owner must complete that email flow before interactive Admin sign-in. No password is stored in source or logs.
5. Deploy the eight composite indexes from an owner-authenticated Firebase CLI session, or grant the existing service account the required Firestore index-admin permission. No indexes were created by the failed permission-checked attempt.

After rebuilding the mobile web app, refresh the Hosting copy before deploying:

```powershell
Set-Location mobile
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run
Remove-Item ..\backend\firebase\public\* -Recurse -Force
Copy-Item -Path build\web\* -Destination ..\backend\firebase\public -Recurse -Force
Set-Location ..\backend\firebase
firebase login
firebase deploy --project monerbondhu-wellness --only hosting:app
```

### Rollback for the staged UI

`backups/hosting_live_pre_newui_20261220.zip` contains the previously deployed
Hosting payload. Restore and redeploy if a published build must be reverted:

```powershell
Remove-Item backend\firebase\public\* -Recurse -Force
Expand-Archive backups\hosting_live_pre_newui_20261220.zip -DestinationPath backend\firebase\public
Set-Location backend\firebase
firebase deploy --project monerbondhu-wellness --only hosting:app
```

Firebase Hosting also keeps every earlier release under **Hosting → Release
history** in the console, which can be rolled back with one click.

## Public website (2026-12-21)

`website/` is the new public platform requested by the uploaded master prompt. The mobile app was not touched.

**Architecture.** Plain HTML + CSS + ES modules, no build step and no npm dependencies (C: has ~0.7 GB free). Firebase JS SDK v10 loads from the official CDN only when a config is available; the config is read from Hosting `/__/firebase/init.json` or an optional `window.MB_FIREBASE_CONFIG`, never hardcoded. Firestore is the content source of truth; `assets/seed/content.json` is a clearly labelled demo fallback for offline/local preview, so a page never shows fake live data.

**Pages** (generated by `node website/tools/generate-pages.mjs`, which also writes `sitemap.xml`, `robots.txt`, `assets/favicon.svg`): home, inspiration, knowledge, article detail (`article.html?slug=…`, Hosting rewrite `/article/**`), resource library, audio/video library, global search, about, contact, privacy, terms, 404. Bengali-first with an English toggle (persisted in localStorage), Noto Serif Bengali/Hind Siliguri typography, responsive nav drawer, WCAG-conscious contrast, reduced-motion support.

**Content model.** New Firestore collections `articles`, `resources`, `categories`, `videoContent`, plus public-write-only `contactMessages` and `newsletterSubscribers`. Existing `audioContent` is reused for audio. Website queries filter on `published == true` only, so no new composite indexes are required.

**Downloads.** Resource cards render real anchors (`download` attribute for same-origin files, `target="_blank" rel="noopener"` for Storage URLs), so browsers handle downloads natively without popup-blocker issues. The counter is a separate Firestore update allowed by rules only as `downloads + 1` with no other field changed on published free resources. Demo files never increment counters.

**Security rules (source only, not deployed).** `firestore.rules` adds validators and role/audit-bound admin writes for the new collections, public reads restricted to published documents, and validated create-only contact/newsletter writes (email format, length caps, `createdAt == request.time`). `storage.rules` allows resource documents (PDF/e-book/office/zip, ≤25 MB) only under `public-content/resources/...` for content admins; existing private prefixes are unchanged.

**Hosting (not deployed).** `firebase.json` has a third target `website` → site `monerbondhu-wellness-web`, serving `backend/firebase/website` (generated by `scripts/sync-website-hosting.ps1`, git-ignored) with security headers, clean URLs and the article rewrite. The existing `app` and `admin` targets are untouched; deploying `hosting:website` cannot overwrite the mobile web app.

**Run locally:** `node website/tools/serve.mjs 8788` → http://127.0.0.1:8788 . Regenerate demo PDFs and their real byte sizes with `node website/tools/generate-demo-files.mjs`.

**Verified in Chrome (local preview):** home/hero/cards/newsletter render; resource search/filter/sort; article detail with related articles; global search across articles/resources/audio/video; audio players; contact form fields; mobile nav drawer at 598 px; English toggle re-renders nav, headings and cards; empty video library shows an honest empty state; console clean on all tested pages. A real download was confirmed (`study-planner.pdf`, 1051 bytes, saved by the browser). Three bugs found by testing were fixed: missing download handler binding, reveal animation leaving asynchronously injected cards at opacity 0 (now a MutationObserver in `ui.js`), and programmatic anchor clicks being blocked by the popup blocker (now native anchors).

**Super Admin bootstrap (2026-12-21).** Created after explicit owner approval, with the admin directory backed up first (`backups/security-pre-deploy-20261221/adminUsers-before.json`) and a rollback record (`superadmin-rollback.json`). Auth user `superadmin@monerbondhu.local`, UID `cWLGWGbfdYXYC9Zedh2oZEmapLz1`, created through the Identity Toolkit admin API with the owner's CLI credential; `adminUsers/{uid}` = roles `[superAdmin]`, active `true`, mustChangePassword `true`. Verified: password sign-in succeeds through the Auth API, the role document reads back correctly, and anonymous Firestore reads of `adminUsers` return **403**. The temporary password exists only in the chat and a file outside the repository; it is never in source, logs or hosting payloads. Live UI sign-in and content publishing are left for the owner's first login, which forces a password change before the console opens. Storage is still uninitialized, so file uploads and Storage rules remain blocked.

**Firebase production deployment (2026-12-21).** Canonical live URLs are now **https://monerbondhu-wellness-web.web.app** (website) and **https://monerbondhu-wellness-admin.web.app** (admin); both were browser-verified after release. The earlier Trae URLs still exist as previews but are not the canonical deployment. Hosting sites `monerbondhu-wellness-web` / `monerbondhu-wellness-admin` were created and are mapped in `backend/firebase/.firebaserc`; the existing `app` target (`monerbondhu-wellness`, mobile web app) was not modified. Firestore rules were backed up to `backups/security-pre-deploy-20261221/live-firestore.rules` (live ruleset `da8d2ef2-...`, 646 lines) and then deployed from source; the only compile issue found was `modifiedFields`, which is not a Firestore diff function — it was replaced with `affectedKeys()` and redeployed cleanly. `firestore.indexes.json` deployed successfully. **Storage rules remain blocked**: production Storage is still uninitialized. Admin login now accepts a username (`superadmin` → private alias email, `resolveAdminLoginIdentifier`) and enforces a first-login password change via `adminUsers.mustChangePassword`; an account owner may only clear that flag, never change roles. 16/16 admin tests pass. The personal Super Admin Auth user and `adminUsers` document are **not created yet** (owner action pending; temporary password generated outside the repo).

**Live free hosting (2026-12-21).** Public website: **https://37qy3msygmceynnyaam.traesite.cn** (site `37qy3msygmceynnyaam`, deployment `dep_6b280e73631a1a65f76a9a7c`, StaticWeb, public). Admin panel: **https://37qvh0z8m9mskg3jabk.traesite.cn** (site `37qvh0z8m9mskg3jabk`, deployment `dep_6b280eef3577560a82808613`, Node 20 FunctionWeb server with gzip, SPA routing, correct WASM MIME and a compileStreaming fallback now committed in `admin/web/index.html`). Both URLs were browser-verified after deployment; the admin shows the sign-in screen with Firebase initialised. Firebase Hosting targets (`website`, `admin`) remain configured but unused because the Firebase CLI has no authorised account; Firestore/Storage rule changes are still source-only, so live Firestore content for the new collections is blocked until an owner-approved rules deployment.

**App releases and countdown (2026-12-21).** New collections `appReleases` (versionName, versionCode, optional https `apkUrl`, fileSizeBytes, releaseDate, bilingual notes, `isLatest`, `published`) and `siteSettings/public` (titles, announcement, logo, contact/social links, `launchAt`). The home page renders the launch countdown from `launchAt` (never resets on refresh; after zero it shows “We are live”), latest APK release with version/date/size/notes, previous release history, and contact/social links via real-time Firestore listeners (`website/assets/js/live.js`, `app-release.js`). With no release or launch date it shows honest empty states and no APK button. Admin supports release create/edit/publish/set-latest and delete with confirmation (`deletable` schema flag, `AdminRepository.deleteContent`); only content admins may delete releases in rules. Verified locally with temporary seed data (countdown ticked across reloads, latest + previous releases rendered), then the seed was restored. No APK exists yet: the Android CI workflow has never run and there is no git remote, so no GitHub Release could be created.

**Admin panel for the website (2026-12-21).** `admin/lib/content_schema.dart` adds six schemas — `articles` (document ID = URL slug), `resources`, `categories`, `videoContent`, plus read-only `contactMessages` and `newsletterSubscribers`. A new `FieldKind.document` / `MediaKind.document` handles downloadable files (pdf, epub, zip, doc/docx, ppt/pptx, xls/xlsx, ≤25 MiB) with the same validated upload/rollback path; `MediaValidation.allowedPublicCollections` now includes `articles`, `resources`, `categories`, `videoContent`. Resource uploads automatically fill `fileSizeBytes` and `fileName`. The dashboard shows live aggregate counts for articles, resources, videos and contact messages. `flutter analyze` is clean and all **14** admin tests pass, including a new test covering website schema permissions and document type/size limits. The release web build (`admin/build/web`, real public Firebase config via dart-defines) boots locally and renders the sign-in screen with Firebase initialised. Authenticated CRUD/upload against production remains unverified until the owner's password reset, Storage initialization and an approved rules deployment.

**Not verified / blocked:** live Firestore reads and writes, Storage uploads, counter increments against production rules, contact/newsletter persistence, and deployment. These require the remaining cloud setup below (Storage initialization, admin password reset, owner-approved rules deployment, creation of the `monerbondhu-wellness-web` Hosting site). No billing-related action was taken; Cloud Functions remain undeployed on the Spark plan.



## Not implemented yet

Real AI service integration, Storage initialization/rules, composite-index permission/deployment, Cloud Functions deployment, cloud migration for existing device-only accounts, real pharmacy ordering and payments, FCM delivery, premium entitlement media, and APK build.

## Honest limitations

- No AI provider, payment gateway, pharmacy partner, or FCM service is connected.
- The new Firestore synchronization rules and first super-admin role are live and access-verified. Storage and Cloud Functions are not deployed, and the required composite indexes remain blocked by service-account permission. Interactive Admin sign-in requires the owner to complete the sent password-reset email.
- The companion is a prepared, rule-based guide — it does not generate free-form answers and must not be presented as an AI model or a clinician.
- Doctor data is intentionally absent rather than fabricated; booking requires verified professionals.
- Pharmacy orders are demo records stored on the device; no pharmacy, delivery, price, or payment exists.
- The Admin source implements secure login, roles, content management and audit logging. Production admin reads and anonymous denials are verified; full CRUD/uploads require the owner's password reset, Storage initialization and the missing indexes.
- Audio content is synthesized demo ambience, not licensed motivational speeches.
- The APK workflow is configured but has never run; no APK exists yet.
- The current JavaScript web release builds with `--no-wasm-dry-run`. The optional WebAssembly compatibility check is blocked by `flutter_secure_storage_web` legacy `dart:html`/`dart:js_util` imports; this does not block the verified JavaScript target, but WASM must not be advertised as supported.

## Running locally

```powershell
. .\scripts\dev-env.ps1
Set-Location mobile
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
Set-Location ..\admin
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
```

The APK path requires the local Android SDK/JDK, which were removed to recover disk space. Use the GitHub Actions workflow instead: push the repo, run **Build Android APK**, and download the `relaxmet-apk` artifact.

## Safety boundaries

- Private companion conversations must never be exposed to admin roles.
- No fabricated professionals, credentials, users, orders, or analytics.
- Payments, subscriptions, and real notifications stay disabled until approved providers and credentials exist.
- Regenerate demo audio with `dart run tool/generate_audio.dart`.

## Project architecture

```text
mobile/lib
  app.dart              App shell, providers, locale wiring
  main.dart             Startup: LocalStore + controllers + initialize()
  core/                 Theme tokens (AppColors), mood styling
  data/                 Controllers, catalogs, local storage, audio adapter
  screens/              All user-facing screens (18)
  widgets/              Shared UI: GlassPanel, GradientButton, charts, player
mobile/test             86 unit/widget/navigation/responsive/sync tests
admin/                  Responsive Firebase admin web app
backend/firebase/       Hosting payload, Firestore/Storage rules, Cloud Functions
scripts/                dev-env.ps1 (portable Flutter), deploy-firebase.ps1
backups/                Source ZIPs and previous Hosting payload
```

State flows one way: screens read controllers through `provider`, controllers
persist through `LocalStore`, and `AppState` owns language, onboarding,
session and settings. Audio playback sits behind the `AudioPlayback` interface
so tests use `FakeAudioPlayback`.

## Required tools

- Flutter SDK (stable, currently 3.47-era) and Dart
- Python 3 (only for serving the built web app locally)
- Node.js 20+ (Cloud Functions build)
- Firebase CLI (deployment only)

## Local development

```powershell
. .\scripts\dev-env.ps1          # puts a portable Flutter on PATH
Set-Location mobile
flutter pub get
flutter run -d chrome            # or an attached device
```

Serve an already built web bundle:

```powershell
python -m http.server 8765 --bind 127.0.0.1 --directory build\web
```

## Testing

```powershell
Set-Location mobile
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test                     # 86 tests
Set-Location ..\admin
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test                     # 13 tests
```

Coverage focus: account/guest flows, audio lifecycle (duplicate taps, seek and
playback failures), companion duplicate-send and persistence failure, mood
storage failure and invalid levels, pharmacy cart quantities/cap/unknown
products, wellness timer lifecycle and zero-progress activities, saved hub,
language switching, onboarding skip, premium and doctor honesty states,
accessibility labels/tooltips, responsive layouts (320–1200 px, 1×–3× density)
and the admin privacy/no-action boundary.

## Quality pass (2026-12-20)

Accessibility contrast: every dark-surface pair used for body text was measured
against WCAG 2.2 AA. `ink` on `navy`/`card`/`navySoft` = 16.6/14.8/14.1:1,
`muted` on the same surfaces = 8.8/7.8/7.4:1, `cyan`/`amber`/`lavender`/`coral`
on `card` = 10.5/10.6/6.2/7.4:1, `midnight` on `cyan` = 12.8:1 — all pass.
One real failure was found and fixed: the onboarding language toggle used
`cyanDark` (#1C9FB8) on the light gradient at 2.96:1; it now uses the new
`AppColors.cyanOnLight` (#0E6B7A) at 5.83:1. `cyanDark` is kept for icons and
indicators, which only need 3:1.

Localization: the app uses inline `context.tr(bengali, english)` pairs. Three
untranslated strings were fixed — the splash tagline, the language screen
privacy footer, and the browser/app title (now `onGenerateTitle`). The
`বাংলা`/`English` option names stay in their own language by design, and admin
copy stays Bengali because it is an internal tool.

Async resilience: `AppState.setLanguage`, `completeOnboarding` and
`setNotification`, plus `PharmacyController.clearCart`, `placeOrder` and
`clearOrders`, now catch storage failures instead of leaking an unhandled async
error, and are covered by tests using failing local stores.

Performance and payload: the web release ships `main.dart.js` = 3,665,838 bytes
(1,036,640 gzip) and `canvaskit/canvaskit.wasm` = 7,315,452 bytes (2,928,397
gzip). The built folder also contains Flutter's alternate renderer builds and
six `*.symbols` debug files (8,616,937 bytes in the staging copy) that neither
`flutter_bootstrap.js` nor `flutter_service_worker.js` references. Removing
them saves hosting space only — the bytes a browser downloads are unchanged —
so they were left in place pending explicit approval.

Flutter SDK note: `flutter analyze` prints info-level `deprecated_member_use`
for `package:flutter/material.dart` because Flutter 3.50 deprecates it in favour
of `package:material_ui/material_ui.dart`. All 40 library and 11 test files use
the old import. Migration is deferred: it touches every widget, changes
`GlobalMaterialLocalizations`, and cannot be validated here because `pub get`
cannot reach the new packages reliably. It is a deprecation notice, not a
warning or error, and nothing in the shipped build depends on it.

Disk space: drive C: has 0.85 GB free. Regenerable folders measured:
`mobile\build` 103.5 MB, `admin\build` 88.3 MB, `mobile\.dart_tool` 61.9 MB,
`admin\.dart_tool` 30.1 MB, `backend\firebase\functions\node_modules` 359.8 MB.
None were deleted because the cleanup was not approved; if space is needed,
delete `mobile\build` and `admin\build` first (they regenerate on the next
`flutter test`/`build`), then `node_modules` (restore with `npm ci`).

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `flutter test` fails with `OS Error 112` | Disk full | Free space; delete `build\test_cache` and old temp folders |
| Web release stops at a WASM dry-run message | `flutter_secure_storage_web` imports `dart:html` | Build JavaScript with `--no-wasm-dry-run` |
| `firebase deploy` says no authorized accounts | CLI session expired | `firebase login` |
| Local preview unreachable | Static server not running | Start `python -m http.server` and check the port |
| Bengali text clips on 320 px | Compact layout not applied | Use the `compact` breakpoint (<360 px) patterns already in Home/Audio |
| `deprecated_member_use` for `package:flutter/material.dart` | Flutter 3.50 moves to `material_ui` | Informational only; migration deferred (see the quality pass note) |

## Deployment checklist

1. `flutter analyze` and `flutter test` pass in `mobile` and `admin`.
2. `flutter build web --release --no-web-resources-cdn --no-wasm-dry-run`.
3. Copy `mobile\build\web\*` into `backend\firebase\public` (remove old files first).
4. Confirm `index.html`, `main.dart.js`, `manifest.json`, images and audio exist.
5. Scan the bundle for secrets (API keys, service-account JSON, private keys).
6. Serve `backend/firebase\public` locally and walk the main flows in a browser.
7. Archive the currently deployed `public` directory before replacing it.
8. `firebase login` → `firebase use monerbondhu-wellness`.
9. `firebase deploy --project monerbondhu-wellness --only hosting:app`.
10. Verify the live URL, then check Console → Hosting → Release history.

Firebase web builds require `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_PROJECT_ID`, `FIREBASE_AUTH_DOMAIN`, and `FIREBASE_STORAGE_BUCKET` as `--dart-define` values. The public web configuration was read from the existing Hosting `/__/firebase/init.json` endpoint and was not hardcoded in Dart. Android CI uses the corresponding GitHub secrets (`FIREBASE_ANDROID_API_KEY`, `FIREBASE_ANDROID_APP_ID`, and the shared project values). No service-account file, admin password, or private server secret is embedded in either bundle.

## Security review summary (read-only)

Reviewed `firestore.rules` and `storage.rules` without deploying them. Strengths: default deny catch-all, owner-scoped private data (`moodEntries`, `wellnessProgress`, `favorites`, `aiConversations`), no admin role can read companion conversations, role documents take precedence over legacy claims, direct admin content writes require operation-specific audit records bound to the exact target mutation, public audio excludes premium content, and Storage separates intentionally public media from private credentials and prescriptions.

Findings to address before enabling the corresponding features:

| Severity | Location | Issue | Recommendation | Status |
|---|---|---|---|---|
| High | `firestore.rules` `appointments` | Owner `update` may change any field except `userId`, including `status` | Constrain create to `status == 'pending'` and prevent owners from changing status/time | Fixed in source, not deployed |
| High | `storage.rules` `professional-credentials` | Owner can `delete` credentials after verification | Make deletion function/verifier-only | Fixed in source, not deployed |
| Medium | `firestore.rules` `users` | Update allows adding arbitrary new fields | Allowlist mutable profile fields | Open |
| Medium | `firestore.rules` `orders`/`prescriptions` | Any `pharmacyAdmin` reads all partners' records | Scope reads by `partnerId` when multi-partner ordering launches | Open |
| Medium | `firestore.rules` `moodEntries`/`favorites`/`wellnessProgress` | Create validates ownership only, no schema/size caps | Add type and length limits | Open |
| Low | `storage.rules` `pharmacy-license-uploads` | Owner can delete a licence upload | Keep uploads immutable once reviewed | Open |

The two High findings are corrected in the rule source only; the published rules still contain the old logic until an approved rules deployment happens. Emulator behaviour tests now cover audit binding, role revocation, public free-audio reads, premium-audio rejection, doctor verification, patient self-pricing rejection and admin media uploads, but execution remains blocked by the emulator JAR download.

