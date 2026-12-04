---
name: webapp-deploy-setup
description: "Set up or update build and deployment automation for a web app or monorepo. Inspect the repository first, ask about unspecified targets and publishing scope, and configure only what the user selected."
---

# Web App Deploy Setup

Configure build, CI, and deployment only for the targets the user requests. Treat build, artifact release, preview deployment, and production deployment as separate outcomes.

## 1. Inspect before asking

Read repository-level agent instructions, then inspect relevant manifests, lockfiles, build scripts, hosting configuration, CI workflows, and existing native platform projects. In a monorepo, identify the correct app and any packages that must be built first.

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

Use the user's selection as a strict scope boundary. For example, an Android-only request must not add or change web, iOS, or desktop release workflows.

If a selected target is not supported by the current project, explain the missing platform foundation and ask before adding a framework or native wrapper. An iOS build requires a macOS/Xcode environment and may require Apple signing and provisioning. Do not imply that a web build alone produces a native mobile app.

## 3. Propose a small, repository-specific change

Before editing, state the selected targets, the files or workflows expected to change, and the verification commands. Reuse the repository's package manager, lockfile, build scripts, CI provider, hosting configuration, and naming conventions. Preserve existing behavior and unrelated workflows.

Prefer the simplest supported deployment path. Do not add a generic deployment configuration layer, new dependency, cloud provider, or workflow matrix unless the repository needs it. Keep compile/build steps separate from publishing or deployment steps.

For static single-page applications, configure the actual production output directory and required route fallback. For server-rendered applications, preserve the required server runtime and do not treat the output as a static site.

## 4. Protect releases and credentials

Never put credentials, signing keys, or secret values in source files, generated logs, or chat output. Configure secret names and tell the user where values need to be added; do not create or rotate secrets.

Do not deploy to production, publish a package, create a release, push commits, or trigger a production workflow unless the user explicitly requested that action. Prefer a local build or preview validation first. Production automation should use explicit, understandable branch or tag triggers and the hosting platform's secret store.

## 5. Verify the selected outcome

Run the narrowest relevant tests and production build for the selected target. Confirm the expected artifact directory or deploy bundle exists and is non-empty. For CI changes, inspect the workflow triggers and commands; do not claim a remote deployment succeeded unless it was actually run and verified.

Report the selected targets, changed files, commands and results, required manual setup, and any unverified or blocked steps. State clearly when production was not deployed.
