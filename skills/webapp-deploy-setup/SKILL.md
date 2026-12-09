---
name: webapp-deploy-setup
description: Set up or update build and deployment automation for a web app or monorepo. Inspect the repository first, ask about unspecified targets and publishing scope, and configure only what the user selected.
---

# Web App Deploy Setup

Configure build, CI, and deployment only for the targets the user requests. Treat build, artifact release, preview deployment, and production deployment as separate outcomes.

## 1. Inspect before asking

Read repository-level agent instructions, then inspect relevant manifests, lockfiles, build scripts, hosting configuration, CI workflows, and existing native platform projects. In a monorepo, identify the correct app and any packages that must be built first.

Check the repository visibility (public or private) when it is available. Inspect existing CI environments and secret names without reading any secret values; if their names are not visible, ask the user for the real names before proposing reuse or adding new ones. Check whether the app relies on relative API/proxy paths such as `/api/*`, a PWA Service Worker, or authorized-domain allowlists for authentication, App Check/CAPTCHA, or CORS.

Map the complete externally reachable surface: authentication and OAuth flows (popup, redirect, or deep link), API/proxy endpoints, storage/database access rules, anti-abuse protections such as App Check/CAPTCHA and CORS, and any user allowlists or roles. Identify which resources are public, authenticated, or restricted, based on repository evidence; do not infer that a client-side check enforces access.

Do not read secret values from `.env` files, credential stores, signing files, or CI settings. It is acceptable to identify expected variable names from code or workflow files. Do not contact hosting APIs or change remote settings unless the user explicitly requests it.

Summarize what the repository already establishes and what remains unknown. Do not ask the user to repeat facts available in the repository.

## 2. Ask only for decisions that are still unknown

If the target platforms are not explicit, ask which outputs they want:

- Web or PWA
- Android
- iOS
- Desktop, with operating systems specified
- CLI

Also ask whether they want a local build, CI artifacts, preview deployments, or a production release. Ask which hosting provider to use only when it cannot be identified from the repository and the choice affects the implementation. Group related unanswered decisions into one concise question using the host's native question interface when available.

For CI releases, ask whether publishing should run on every push to the main branch (for example, `main`/`master` in a feature-branch workflow), only for semantic-version tags such as `v*`, or manually.

If installers or binaries must be publicly downloadable and the repository is private, explain that its Release assets are not public. Ask where to host the artifacts and any update feed, for example in public object storage, a separate public release repository, or an app store. Ask for the actual names of existing CI secrets to reuse instead of inventing new ones.

Before configuring any exposed artifact, update feed, or endpoint, ask which access model applies: openly public, available only to authenticated users, or restricted by an allowlist/roles. Never make a bucket, artifact, feed, or endpoint public when the app uses an allowlist or other access control; clarify any conflict before proceeding. For native targets or WebViews, ask how login should work: in-app redirect, system browser with a deep link, or another supported provider/flow. Explain that desktop/mobile WebViews often block OAuth popups such as `signInWithPopup` or `window.open`, and some identity providers disallow embedded WebViews.

Use the user's selection as a strict scope boundary. For example, an Android-only request must not add or change web, iOS, or desktop release workflows.

If a selected target is not supported by the current project, explain the missing platform foundation and ask before adding a framework or native wrapper. An iOS build requires a macOS/Xcode environment and may require Apple signing and provisioning. Do not imply that a web build alone produces a native mobile app.

For Android APK/AAB releases, ask which ABI targets are needed: `aarch64` alone (suitable for modern devices and potentially about 4x faster to build than all ABIs) or all required ABIs. Confirm the release-signing setup and the CI secret names for a persistent keystore, key alias, keystore password, and key password; never use an ephemeral keystore for releases because users need the same signing identity for in-place updates.

## 3. Propose a small, repository-specific change

Before editing, state the selected targets, the files or workflows expected to change, and the verification commands. Reuse the repository's package manager, lockfile, build scripts, CI provider, hosting configuration, and naming conventions. Preserve existing behavior and unrelated workflows.

Prefer the simplest supported deployment path. Do not add a generic deployment configuration layer, new dependency, cloud provider, or workflow matrix unless the repository needs it. Keep compile/build steps separate from publishing or deployment steps.

For static single-page applications, configure the actual production output directory and required route fallback. For server-rendered applications, preserve the required server runtime and do not treat the output as a static site.

When adding a native wrapper around a web app (for example, a desktop or mobile wrapper), route relative API/proxy calls to the production origin and allow the wrapper's origin in backend CORS rules (for example, `tauri://localhost`, `http://tauri.localhost`, `https://tauri.localhost`, or `capacitor://localhost`, as applicable). Also add the wrapper origin to any relevant authorized-domain settings for authentication, CAPTCHA/App Check, or other security providers. Disable the PWA Service Worker inside the native wrapper and avoid conflicting browser-install prompts on operating systems covered by a native installer. If installers are distributed outside app stores, provide for a lightweight version-check endpoint or manifest such as `latest.json`, served with `no-cache`, so the app can notify users about updates.

For wrapper login, explain that even an in-app OAuth redirect can fail because of storage partitioning or provider policies. When the provider requires external OAuth, use the system browser and a deep link back to the app; on desktop, handle the link in the existing single app instance. Strictly validate the deep link scheme and host, return tokens only in the URL fragment (`#`), verify the OAuth `state` value to prevent CSRF, and show a confirmation screen in the browser tab before returning to the app.

Check URL builders for relative asset and media references as well as API/XHR requests: paths used by elements such as `<img src="/...">` must resolve to the production origin in the native runtime.

For Android packaging, verify launcher artwork stays within the Adaptive Icon safe zone (about the central 62%). Test system bars and insets, including edge-to-edge layout, display cutouts, and the IME/keyboard; ensure they do not cover the app header or dock when the WebView reports `safe-area-inset` as `0px`.

For `latest.json` update notifications and installer/APK downloads in native wrappers, do not download binaries from a WebView using `blob:` URLs (`<a download>`), in-memory `fetch()` or SDK byte downloads, or `window.open()`; desktop and mobile WebViews may ignore or silently stall these flows. For public artifacts, open the installer or release URL in the system browser via the wrapper's native opener API, or use a dedicated native updater (such as Tauri Updater) only when explicitly configured. For authenticated or restricted artifacts, call an authorized backend endpoint or storage SDK solely to obtain a short-lived signed download URL—enforcing authentication and allowlists at the server or storage boundary—then hand that URL to the system browser so the OS download manager handles `.exe`/`.msi`/`.dmg`/`.apk` files natively. On Android, do not install APKs from WebView JavaScript unless an explicit native bridge implements `FileProvider`, an install intent, and `REQUEST_INSTALL_PACKAGES`. Make the update button/banner resilient: use `try`/`catch`/`finally` with a timeout so its spinner cannot hang indefinitely, show failures visibly, and provide a manual fallback (copying the link or opening the release page for public artifacts; retrying or opening the authenticated web download page for restricted ones).

When an Android native bridge stages an APK for installation, verify that the resolved canonical destination is the exact expected app-private update directory and that this directory is covered by the configured `FileProvider` paths. Do not rely only on a directory's name or assume that a framework-specific app-data path is the same as Android's `filesDir`. Validate that the staged file exists and is non-empty before creating the installer intent.

For self-update releases, verify that the app's displayed/runtime version, native package version, update manifest version, and artifact filename all identify the same release. Upload and verify the installer artifact before updating the "latest" manifest or feed to point to it; fail the release if the referenced artifact is missing or does not match the expected version.

Implement protected API calls and data access according to the user's chosen access model, using authenticated client SDKs or authorized API requests with the required security tokens rather than exposing direct public URLs, and enforce authorization at the service or storage boundary rather than only in the client. Make login failures visible in the UI instead of swallowing errors, and provide a redirect, deep-link, or other fallback compatible with the selected WebView/runtime.

For Android builds on Linux CI runners such as `ubuntu-latest`, prefer the runner's existing `sdkmanager`; explicitly accept licenses and install only the required Android platform, build-tools, and NDK versions. Avoid setup actions that try to install the deprecated `tools` package.

## 4. Protect releases and credentials

Never put credentials, signing keys, or secret values in source files, generated logs, or chat output. Configure secret names and tell the user where values need to be added; do not create or rotate secrets.

For Android APK/AAB releases, configure the CI secret store with the persistent release keystore, alias, and passwords. Sign release artifacts and verify them in CI with `zipalign` and `apksigner`; fail the release if the APK is unsigned or signature/alignment verification fails. Android rejects unsigned APKs, and replacing the signing key prevents in-place updates.

Do not deploy to production, publish a package, create a release, push commits, or trigger a production workflow unless the user explicitly requested that action. Prefer a local build or preview validation first. Production automation should use explicit, understandable branch or tag triggers and the hosting platform's secret store.

## 5. Verify the selected outcome

Run the narrowest relevant tests and production build for the selected target. Confirm the expected artifact directory or deploy bundle exists and is non-empty. Run a live smoke test of the frontend and backend/proxy in a browser or local runtime to verify OS/target detection and catch silent runtime failures such as missing database queries/indexes or CORS errors before declaring the setup deploy-ready. Test a real login flow in the selected runtime (browser and/or native wrapper), and verify that restricted resources cannot be accessed without authentication and authorization. For apps with an update banner/notifier, test its action inside the actual target native runtime (for example, Windows and/or Android) using a real or mocked newer `latest.json`; confirm the download launches in the system browser or configured native updater, and that failed requests clear the loading state and show a visible error. For CI changes, inspect the workflow triggers and commands; do not claim a remote deployment succeeded unless it was actually run and verified.

For native self-updates, test a real upgrade from an installed version N to N+1, not only the updater UI or a mocked manifest. Verify that the update feed resolves to an existing, correctly signed artifact with the expected version and package identity, and confirm the installer is actually launched. Record clearly if the native build or device test could not be run.

Report the selected targets, changed files, commands and results, required manual setup, and any unverified or blocked steps. State clearly when production was not deployed.

---

MIT License notice for the source: Copyright (c) 2026 The Web App Deploy Agent Kit contributors. Preserve the copyright and permission notice when redistributing this skill.
