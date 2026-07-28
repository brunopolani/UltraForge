# UltraForge Repository Project Plan

## 1. Purpose

This document proposes the repository-level work needed to launch **UltraForge**, an
open-source firmware project based on the Chameleon Ultra firmware. It covers:

- `README.md`
- `ROADMAP.md`
- `CHANGELOG.md`
- `CONTRIBUTING.md`
- GitHub issue templates
- a pull request template
- GitHub Actions workflow structure

This is a planning document only. It does not propose source-code changes, and its
implementation should be performed as a separate, reviewable documentation and
repository-infrastructure change.

## 2. Repository audit summary

The repository is currently a close copy of the upstream Chameleon Ultra project.
The firmware, bootloader, Python CLI, native recovery tools, Nordic SDK, hardware
files, and resource files are all present. The Git remotes show both the UltraForge
fork and the upstream project:

- `origin`: `brunopolani/UltraForge`
- `upstream`: `RfidResearchGroup/ChameleonUltra`

The repository already contains `README.md`, `CONTRIBUTING.md`, `CHANGELOG.md`,
issue templates, and seven GitHub Actions workflows. There is no `ROADMAP.md` and
no pull request template.

The current repository-facing material should not simply be deleted. It contains
useful build instructions, project history, contributor credit, hardware context,
and upstream links. However, most of it still presents the repository as the
official Chameleon Ultra project rather than as UltraForge.

Key findings that should guide the implementation:

1. `README.md` is primarily an upstream distributor/community link page. It does
   not explain UltraForge's goals, its relationship to upstream, supported
   hardware, project maturity, build entry points, contribution path, or security
   and responsible-use expectations.
2. `CONTRIBUTING.md` is useful but still branded for Chameleon Ultra. It covers
   commit and Python style at a high level, but omits firmware build commands,
   test commands, issue/PR workflow, generated/vendor-file policy, changelog
   policy, DCO/sign-off decision, security reporting, and upstream-sync guidance.
3. `CHANGELOG.md` contains valuable inherited history through Chameleon Ultra
   `v2.2.0`. Its link-reference syntax is currently incomplete or malformed
   (`[v2.2.0][2026-07-04]` without matching link definitions), and it does not
   establish where UltraForge history begins.
4. The issue templates contain stale upstream URLs and labels, do not ask for
   UltraForge version/commit or hardware variant in a structured way, and do not
   provide dedicated paths for documentation, compatibility, or security issues.
5. There is no pull request template, so reviewers cannot consistently require
   scope, testing evidence, hardware evidence, compatibility notes, changelog
   treatment, or confirmation that unrelated generated files were excluded.
6. CI builds firmware for both `ultra` and `lite`, builds the client on Linux,
   macOS, and Windows, and runs Ruff and Pyrefly. These are good capabilities to
   preserve, but workflow responsibilities and trust boundaries need revision.
7. The PR handler uses `pull_request_target`, checks out the pull request head,
   executes contributor-controlled build content, and grants package write
   permission to the firmware workflow. That is an unsafe trust combination.
   Untrusted PR code should run under `pull_request` with read-only permissions
   and no repository secrets.
8. The firmware workflow rebuilds and pushes the builder image to GHCR during
   every build. Validation, toolchain-image publication, and firmware compilation
   should be separate operations.
9. The push workflow runs expensive builds on every branch push, force-updates a
   shared `dev` tag, and publishes a mutable prerelease. Release and continuous
   integration responsibilities should be separated and concurrency-controlled.
10. The client build still calls itself a placeholder, contains a suspicious
    Windows `pre_command` (`? .`), installs dependencies outside the committed
    `uv.lock`, and labels the client job as “Build Firmware” in caller workflows.
11. The Python checks use fallback expressions that can mask a failed `uv` command
    by running a globally installed tool. CI should have one deterministic
    dependency path and should fail clearly.
12. The Pages workflow assumes a separately maintained GitHub wiki. The new
    repository should decide explicitly whether canonical documentation lives in
    tracked files, the wiki, or both. Tracked documentation should be the default
    source of truth.
13. The repository includes an embedded Nordic SDK and a DFU signing-key path.
    Documentation must distinguish project-owned code from vendored components,
    preserve third-party notices, and clearly document that public development
    signing material must never be represented as a production trust root.

## 3. Project-wide documentation principles

All new repository material should follow these principles:

- **State the fork relationship plainly.** UltraForge is based on Chameleon Ultra;
  it is not the upstream project and should not imply endorsement by the upstream
  maintainers.
- **Preserve attribution.** Keep the existing copyright, license, author, and
  release-history information. Link to upstream and explain how inherited history
  is represented.
- **Avoid unsupported promises.** Describe only hardware and functionality
  evidenced by the repository. Mark intended features as roadmap items rather
  than current capabilities.
- **Use repository-relative links.** Links to files such as the contributing
  guide, roadmap, changelog, license, and local documentation should survive forks.
- **Separate users from contributors.** The README should be a concise entry
  point; detailed development instructions belong in `CONTRIBUTING.md`.
- **Make hardware requirements explicit.** Firmware defects often depend on
  device type, board revision, transport, firmware commit, and client version.
- **Set a responsible-use expectation.** RFID research and emulation functionality
  should be used only on systems and credentials the user owns or is authorized
  to test. This should be a short, prominent statement, not an attempt at legal
  advice.
- **Treat security reports separately.** Vulnerabilities, leaked credentials, or
  unsafe flashing/signing behavior should not be solicited through public issues.
  Enable GitHub private vulnerability reporting or publish a dedicated private
  contact before linking to it.
- **Keep claims maintainable.** Badges, supported-version tables, and status
  statements must point to checks or policies the maintainers actually operate.

## 4. Proposed `README.md`

### Goal

Replace the upstream-oriented landing page with a clear UltraForge entry point
that lets a visitor answer, in order: What is this? How is it related to Chameleon
Ultra? Is it usable yet? What hardware does it target? How do I build or install
it? Where do I report problems or contribute?

### Proposed structure and content

1. **Project header**
   - UltraForge name and a one-sentence description.
   - A short maturity label such as “early development” until maintainers define
     the first supported release.
   - Only verified badges: license, firmware CI, client CI, and latest release.
   - Do not reuse upstream branding as the UltraForge logo without confirming
     trademark and asset permission. A neutral text header is sufficient at
     launch.

2. **What UltraForge is**
   - Explain that it is community-developed firmware based on Chameleon Ultra.
   - Summarize the intended differentiator in one or two sentences. If that
     differentiator has not yet been agreed, say that the initial goal is to
     establish a maintainable downstream and publish priorities in the roadmap.
   - State that the repository also contains inherited bootloader, CLI, hardware
     resources, and build tooling so users are not surprised by the scope.

3. **Relationship to Chameleon Ultra**
   - Link to `RfidResearchGroup/ChameleonUltra`.
   - Credit its maintainers and contributors.
   - Say that UltraForge is an independent downstream project unless an official
     relationship is later established.
   - Explain that compatibility with upstream clients/protocols is a goal to be
     documented and tested, not assumed for every future release.
   - Link to `LICENSE`, `AUTHORS.md`, and the inherited section of `CHANGELOG.md`.

4. **Project status**
   - Use a small table with “Area”, “Status”, and “Notes” for firmware, bootloader,
     CLI, hardware targets, automated tests, releases, and documentation.
   - Initially mark inherited capabilities as “baseline under validation,” not as
     UltraForge-certified.
   - Link to `ROADMAP.md` for planned work and GitHub Releases for supported
     artifacts.

5. **Supported hardware**
   - List Chameleon Ultra and Chameleon Lite because the current build matrix
     explicitly builds `ultra` and `lite`.
   - Ask users to verify board revision and release notes before flashing.
   - Do not claim support for clones or derivative boards until maintainers define
     a compatibility policy and test them.

6. **Safety and responsible use**
   - Warn that flashing firmware can make a device temporarily unusable and that
     users should retain a recovery path.
   - State that RFID functionality is for authorized research, interoperability,
     development, and testing.
   - Direct vulnerability reports to the private security channel once enabled.

7. **Getting started**
   - Provide two clearly separated routes:
     - **Use a release:** download only from the UltraForge GitHub Releases page,
       verify the target (`ultra` versus `lite`), read release notes, and follow a
       versioned flashing guide.
     - **Build from source:** link to the exact section in `CONTRIBUTING.md`, with
       the existing Docker build as the recommended reproducible route.
   - Do not publish a flashing command in the README until the signing-key,
     recovery, and artifact-naming policy has been validated.

8. **Repository layout**
   - Brief table for `firmware/`, `software/`, `hardware/`, `resource/`, `docs/`,
     and `.github/`.
   - Identify `firmware/nrf52_sdk/` as vendored third-party code.

9. **Contributing and communication**
   - Link to `CONTRIBUTING.md`, issue chooser, pull request template, and roadmap.
   - List only communication channels controlled or explicitly adopted by
     UltraForge. Retain upstream communities under a separately labeled
     “Upstream community” subsection if useful.
   - Ask usage questions to go to Discussions rather than bug reports, if GitHub
     Discussions is enabled.

10. **License and acknowledgements**
    - Link to the repository license and third-party license locations.
    - Thank the Chameleon Ultra project and existing contributors.
    - Avoid calling UltraForge “official” with respect to Chameleon Ultra.

### Why this change is needed

The README is the project's identity and trust boundary. The current file routes
people to upstream distributors, wiki pages, and communities without explaining
why UltraForge exists. The proposed version makes the fork transparent, avoids
misrepresenting maturity, and gives users a safe route to releases and
contributors a direct route to development material.

## 5. Proposed `ROADMAP.md`

### Goal

Create a lightweight, outcome-based roadmap. It should communicate priorities
without becoming a duplicate issue tracker or promising dates that the project
cannot guarantee.

### Proposed structure and initial milestones

1. **Roadmap policy**
   - The roadmap expresses direction, not a delivery commitment.
   - GitHub issues hold implementation detail and acceptance criteria.
   - Every roadmap item should link to a tracking issue or milestone once one
     exists.
   - Status vocabulary: `Planned`, `In progress`, `Blocked`, `Complete`, and
     `Deferred`.
   - Review the roadmap at each release or at least quarterly.

2. **Phase 0 — Project foundation**
   - Establish UltraForge identity, governance contacts, responsible-use language,
     and upstream attribution.
   - Replace repository templates.
   - Define supported targets and minimum host/toolchain versions.
   - Establish deterministic, least-privilege CI.
   - Decide private security reporting and DFU signing/release-key policy.
   - Record an upstream baseline commit/tag and an upstream synchronization
     procedure.
   - Exit criterion: a clean pull request can be built and checked without secrets,
     and documentation accurately describes the project.

3. **Phase 1 — Baseline reproducibility**
   - Reproduce firmware builds for Ultra and Lite from a pinned toolchain image.
   - Reproduce CLI/native-tool builds on supported operating systems.
   - Publish checksums and provenance for release artifacts.
   - Create smoke-test fixtures or documented hardware test procedures.
   - Audit vendored dependencies, licenses, and generated artifacts.
   - Exit criterion: maintainers can recreate release artifacts from a tag and
     record the test evidence.

4. **Phase 2 — Compatibility and quality**
   - Define protocol/client compatibility expectations.
   - Add host-side unit tests and firmware static analysis where feasible.
   - Add a hardware-in-the-loop test plan, initially manual if hardware runners
     are unavailable.
   - Triage inherited issues and document known limitations.
   - Establish versioning and compatibility guarantees.
   - Exit criterion: the first UltraForge-supported release has documented
     compatibility and known limitations.

5. **Phase 3 — UltraForge features**
   - Reserve this phase for features that distinguish UltraForge.
   - Do not invent specific features in the repository plan. Add them only after
     maintainers create scoped proposals with use cases, compatibility impact,
     security impact, and acceptance tests.

6. **Ongoing work**
   - Upstream synchronization and contribution-back review.
   - Documentation, dependency updates, security response, release maintenance,
     and community triage.

7. **Non-goals / not yet committed**
   - List unsupported boards, protocols, clients, or delivery dates explicitly
     once decisions are made.
   - State that roadmap presence does not mean a feature is available.

### Why this change is needed

The current feature-request template points to an upstream wiki roadmap and
wishlist. UltraForge needs its own priorities and completion criteria. Milestone
phases keep the roadmap useful even before the project has enough information to
promise specific feature dates.

## 6. Proposed `CHANGELOG.md`

### Goal

Preserve the inherited Chameleon Ultra history while establishing an unambiguous
UltraForge release timeline.

### Proposed format

Use Keep a Changelog categories and Semantic Versioning unless maintainers
document a different compatibility model:

```text
# Changelog

All notable changes to UltraForge are documented here.

## [Unreleased]
### Added
### Changed
### Deprecated
### Removed
### Fixed
### Security

## [0.1.0] - YYYY-MM-DD

## Inherited Chameleon Ultra history
The entries below predate the UltraForge fork and are preserved for attribution
and context. They do not represent UltraForge releases.
...
```

### Required decisions and details

- Start UltraForge at `0.1.0` unless compatibility and release maturity justify a
  different version. Do not silently continue upstream's `2.x` sequence without
  documenting the compatibility implication.
- Record the exact upstream baseline commit (currently `f349dbe` in this checkout)
  and corresponding upstream release/tag after verifying the tag.
- Move existing entries under an “Inherited Chameleon Ultra history” heading
  without rewriting contributor credit.
- Repair release headings to valid Keep a Changelog syntax:
  `[2.2.0] - 2026-07-04`, not `[v2.2.0][2026-07-04]`.
- Add link definitions for comparisons at the bottom of the file, using the
  UltraForge repository for UltraForge releases and upstream URLs for inherited
  releases.
- Require only user-visible, compatibility, security, build/release, or important
  operational changes. Do not turn the changelog into a commit log.
- Let a PR select “not user-visible / no changelog entry” with an explanation.
  Avoid a bot that comments on every PR regardless of relevance.
- Keep security entries appropriately vague until a fix is released and affected
  versions are known.

### Why this change is needed

Erasing inherited history would discard attribution; presenting inherited
versions as UltraForge releases would be misleading. A clear boundary solves both
problems and gives the new project freedom to establish an honest pre-1.0
versioning policy.

## 7. Proposed `CONTRIBUTING.md`

### Goal

Turn the current high-level advice into a reproducible contributor contract for
firmware, CLI, native tools, documentation, and repository automation.

### Proposed structure

1. **Welcome, scope, and code of conduct**
   - Welcome contributions and link to `CODE_OF_CONDUCT.md` once adopted.
   - State that contributors must have permission to submit their work.
   - Decide whether DCO sign-off is required; do not add a sign-off checkbox until
     enforcement and maintainer policy exist.

2. **Before opening an issue or PR**
   - Search existing issues and the roadmap.
   - Use Discussions for support if enabled.
   - Use private security reporting for vulnerabilities.
   - Open a design issue before large protocol, storage-format, bootloader,
     security, or hardware-support changes.

3. **Repository and upstream workflow**
   - Explain `origin` versus `upstream`.
   - Describe how maintainers import upstream changes and how contributors should
     avoid mixing upstream syncs with feature work.
   - Encourage sending generally useful fixes upstream when appropriate, while
     making clear this is not a condition of contribution.

4. **Development environment**
   - List Git, Docker, Python, `uv`, CMake, and platform prerequisites with
     supported versions aligned to CI.
   - Document submodules if any are introduced; none should be implied now.
   - State that Docker is the reference firmware toolchain.

5. **Firmware build**
   - From `firmware/`, document:
     - `docker compose up --pull=always build-ultra`
     - `docker compose up --pull=always build-lite`
   - Explain that `firmware/objects/` is replaced by the build and should not be
     committed.
   - Explain direct `firmware/build.sh` prerequisites only if maintainers commit
     to supporting them.
   - Warn contributors not to treat the repository development DFU key as a
     production signing credential.

6. **CLI and native tools**
   - Use `uv sync --dev` from `software/`.
   - Document exact Ruff, Pyrefly, and test commands that CI runs.
   - Document the CMake build for `software/src`.
   - Resolve the current split between `pyproject.toml`, `uv.lock`, and
     `script/requirements.txt`; until then, say which file is authoritative.

7. **Testing expectations**
   - Map change type to required evidence:
     - documentation: link and command review;
     - Python: lint, type check, and relevant tests;
     - native tools: configure/build plus relevant tests;
     - firmware: both target builds unless target-specific, plus hardware evidence
       where behavior depends on RF, buttons, BLE, USB, flash, or power;
     - workflows: syntax/action validation and least-privilege review.
   - Allow “not tested on hardware” when clearly declared; do not encourage false
     checkbox confirmation.

8. **Style and scope**
   - Retain the useful atomic PR/commit and Conventional Commit guidance.
   - Correct spelling and clarify whether Conventional Commits are recommended or
     required.
   - State that vendored SDK files, generated binaries, archives, and mass
     formatting must not be changed incidentally.
   - Require source and attribution for imported code or protocol material.

9. **Commit, changelog, and PR process**
   - Link to the PR template.
   - Define changelog-worthy changes and the “not applicable” path.
   - Require compatibility and migration notes for protocol, command, persistent
     data, bootloader, or DFU changes.
   - Describe review, requested changes, merge strategy, and maintainer authority.

10. **Reporting security issues**
    - Point only to an enabled private reporting mechanism.
    - Ask reporters not to include secrets, credential dumps, or sensitive RFID
      data in public issues.

### Why this change is needed

The current guide gives good collaboration advice but does not let a new
contributor reproduce the checks that decide whether a change is mergeable.
Documenting the same commands CI executes reduces review cycles and makes
expectations fair across firmware and client contributions.

## 8. Proposed GitHub issue templates

Prefer GitHub issue forms (`.yml`) over free-form Markdown. They provide required
fields and more consistent triage data. Use only labels that are created in the
repository; templates should not silently reference upstream label names.

### `.github/ISSUE_TEMPLATE/config.yml`

- Keep blank issues disabled initially.
- Add a link to GitHub Discussions for usage/help only after Discussions is
  enabled.
- Add a link to the roadmap.
- Add a security contact link only after private vulnerability reporting or a
  monitored private address exists.
- Remove the current upstream “Official channels Chameleon Ultra Community” link
  or label it explicitly as upstream rather than UltraForge support.

### `bug_report.yml`

Required fields:

- concise summary;
- affected component: firmware, bootloader/DFU, Python CLI, native tool, build/CI,
  documentation, or other;
- UltraForge release or full commit SHA;
- hardware model and board revision;
- host OS/version and connection method (USB/BLE/TCP/not applicable);
- client name and version;
- exact reproduction steps;
- expected and actual behavior;
- reproducibility/frequency;
- logs as text, with a reminder to remove secrets, keys, credential data, device
  identifiers, and unrelated tag contents;
- regression question and last known working version;
- attempted troubleshooting;
- checkboxes for latest applicable release, duplicate search, and authorized use.

Apply labels such as `type: bug` and optionally a component label through template
automation only if those labels are provisioned.

### `feature_request.yml`

Required fields:

- problem/use case rather than only a desired implementation;
- affected component and hardware;
- proposed behavior;
- alternatives/workarounds;
- upstream compatibility impact;
- protocol, storage, security, and user-interface impact;
- willingness to help implement/test;
- duplicate and roadmap checks.

Avoid language claiming the project is in its infancy indefinitely. Link to the
UltraForge roadmap rather than upstream wishlist pages.

### `documentation.yml`

Add a small dedicated form for incorrect, missing, or confusing documentation:

- affected page/file and link;
- what is wrong or missing;
- proposed correction;
- version/hardware context if relevant.

Documentation reports have different reproduction needs and should not be forced
through the firmware bug form.

### `hardware_compatibility.yml` (add after support policy is defined)

Use for a new board revision or derivative device:

- manufacturer/model and board revision;
- evidence/source for hardware differences;
- tested firmware commit;
- build and flashing result;
- USB, BLE, LF, HF, buttons, LEDs, battery, sleep/wake, and recovery results;
- logs/photos with privacy guidance;
- explicit statement that a report is not a support guarantee.

Until a compatibility policy exists, omit this form instead of inviting reports
that cannot be triaged.

### Security reports

Do **not** create a public security issue template. Configure GitHub private
vulnerability reporting and add `SECURITY.md` in a later repository-hardening
change, or publish a monitored private address. The issue chooser should tell
users not to disclose vulnerabilities publicly.

### Why these changes are needed

Firmware triage depends on precise device and version information. Structured
forms reduce back-and-forth, separate support from defects, and prevent the
current templates from sending UltraForge users to stale upstream locations.

## 9. Proposed pull request template

Create `.github/PULL_REQUEST_TEMPLATE.md` with the following sections:

```text
## Summary
What changed, and why?

## Related issue
Closes/Fixes/Relates to ...

## Change type
- Firmware
- Bootloader/DFU
- CLI/native tools
- Documentation
- CI/repository infrastructure
- Upstream synchronization

## Compatibility and risk
Targets, protocol/API changes, persistent-data or DFU impact, security impact,
and rollback/recovery notes.

## Validation
Commands run, targets built, automated test output, and hardware tested.

## Changelog
Entry added, or explanation of why no user-visible entry is needed.

## Contributor checklist
Focused scope; no unrelated generated/vendor changes; docs updated; attribution
preserved; no secrets or sensitive tag data; authorized testing only.
```

Checkboxes should represent actions a contributor can truthfully verify. Do not
require hardware testing for every PR; provide explicit `not applicable` and `not
tested on hardware` choices. Ask for logs or screenshots only when useful, and
never ask contributors to paste secrets or captured credential data.

### Why this change is needed

A consistent template makes compatibility and physical-device validation visible
before review. It also provides a deliberate path for documentation-only and
upstream-sync PRs, which should not be forced to claim irrelevant test coverage.

## 10. Proposed GitHub Actions workflow structure

### Design rules

- Untrusted PRs run with `pull_request`, read-only repository permissions, and no
  secrets.
- Never check out and execute fork code in `pull_request_target`.
- Set top-level or job-level `permissions` explicitly; default to `contents: read`.
- Pin third-party actions to full commit SHAs, with a version comment. Use a
  dependency updater to keep pins current.
- Add `timeout-minutes` and concurrency cancellation to validation jobs.
- Use path filters only for expensive component jobs; retain one lightweight
  required check that always reports a result.
- Upload artifacts with short retention on PRs. Release artifacts should come
  from a tag-controlled release workflow, not a PR.
- Avoid shell constructions that interpolate untrusted event data.
- Keep build, validation, publication, and deployment as separate trust domains.
- Prefer immutable toolchain image digests and locked dependencies.
- Make required status-check names stable.

### Proposed workflow files

#### `ci.yml` — pull request and branch validation

Triggers:

- `pull_request`
- pushes to `main`
- `workflow_dispatch`

Responsibilities:

- detect changed areas;
- call reusable firmware and client validation workflows;
- run documentation/repository checks;
- publish no packages or releases;
- use concurrency such as `ci-${{ github.workflow }}-${{ github.ref }}` with
  cancellation for superseded runs;
- use only `contents: read`.

This replaces the current `on_pr.yml` and most validation behavior in
`on_push.yml`.

#### `_firmware-build.yml` — reusable firmware build

Use `workflow_call` with target and artifact-retention inputs.

Responsibilities:

- check out the requested trusted event SHA;
- build `ultra` and `lite` in a matrix;
- run a pre-published toolchain image pinned by digest, or build locally without
  pushing;
- validate that expected HEX and DFU ZIP outputs exist and are non-empty;
- upload clearly named artifacts including target and commit;
- optionally output hashes for downstream release use.

It must require only `contents: read`. Remove `packages: write`. Do not build and
publish the toolchain image inside this workflow.

#### `_client-checks.yml` — reusable CLI/native validation

Responsibilities:

- set up the CI-supported Python version(s);
- install from `uv.lock` deterministically;
- run Ruff, Pyrefly, and the repository's test suite;
- configure and compile `software/src` with CMake;
- optionally run a packaging smoke test on Linux, macOS, and Windows after the
  current PyInstaller configuration and Windows placeholder are repaired.

Replace the fallback `uv ... || global-tool ...` approach with explicit steps that
fail on the first real error. If multiple installation modes are intentionally
supported, test them as separate named matrix jobs.

#### `toolchain-image.yml` — controlled builder publication

Triggers:

- changes to `firmware/Dockerfile` or explicitly tracked toolchain inputs on
  `main`;
- manual dispatch;
- optionally a version tag dedicated to the toolchain.

Responsibilities:

- build and scan the image;
- publish to GHCR only from the protected default branch;
- emit a digest;
- update the digest consumed by firmware CI through a reviewed PR.

This makes routine PR firmware builds read-only and reproducible.

#### `release.yml` — tagged release

Trigger:

- tags matching the documented UltraForge version convention, preferably
  `v*.*.*`;
- optional manual dry-run that does not publish.

Responsibilities:

- verify the tag belongs to the protected repository and expected commit;
- build firmware and client from the tag;
- run all release gates;
- generate SHA-256 checksums and, where feasible, provenance/attestations;
- create a draft release first;
- attach target-specific, unambiguous artifacts;
- publish only after maintainer approval through a protected environment.

Do not force-move release tags. Do not use the existing mutable `dev` tag as part
of the stable release mechanism.

#### `nightly.yml` — optional development artifacts

If maintainers want latest-main artifacts:

- trigger on a schedule and manual dispatch, or after successful main CI;
- publish artifacts with commit SHA and expiration;
- use a clearly marked prerelease only if users genuinely need it;
- never rewrite a Git tag to simulate a moving branch.

This replaces the force-updated `dev` tag behavior.

#### `docs.yml` — documentation checks

Responsibilities:

- check Markdown style and links with a small, documented configuration;
- validate YAML and repository template structure;
- verify relative links and required project files;
- avoid failing on intentional example URLs or archived upstream links through a
  reviewed allowlist.

Run on relevant paths and as part of the stable required CI surface.

#### `pages.yml` — optional documentation deployment

Adopt this only after choosing a documentation source of truth:

- preferred: build tracked `docs/` content from the repository;
- alternative: keep the wiki deployment, but document that the wiki is canonical
  and ensure it is backed up/reviewable.

Deployment should run only from protected `main`, use the GitHub Pages
environment, and retain the minimum `pages: write` and `id-token: write`
permissions in the deployment job.

#### `dependency-review.yml` and automated dependency updates

For pull requests, run GitHub's dependency review where supported. Configure
Dependabot or Renovate for GitHub Actions, Python/uv, Docker base images, and
other supported manifests. Group low-risk updates and keep toolchain updates
separately reviewable.

### Existing workflow disposition

| Current workflow | Proposed action | Reason |
| --- | --- | --- |
| `on_pr.yml` | Replace with `ci.yml` | Remove unsafe `pull_request_target` execution and write permission. |
| `on_push.yml` | Split into `ci.yml`, `release.yml`, and optional `nightly.yml` | Separate validation from publication; eliminate forced mutable tag. |
| `build_firmware.yml` | Refactor into `_firmware-build.yml` | Reuse read-only builds without publishing the builder image. |
| `build_client.yml` | Refactor into `_client-checks.yml` | Combine deterministic quality checks, native build, and packaging gates. |
| `python-checks.yml` | Fold into `_client-checks.yml` | Avoid duplicated setup and masking fallbacks. |
| `changelog_reminder.yml` | Replace with PR-template/check logic | Avoid privileged commenting workflow and allow justified no-entry changes. |
| `deploy_wiki_to_pages.yml` | Retain only after docs-source decision; otherwise replace with `pages.yml` | Make canonical documentation and deployment ownership explicit. |

### Rollout order

1. Add the new read-only PR validation workflow without making it required.
2. Confirm firmware and client builds on representative branches and fork PRs.
3. Pin actions and the firmware toolchain image; provision repository labels and
   protected environments.
4. Make stable CI jobs required in branch protection.
5. Disable the old PR and push handlers.
6. Test release workflow with a non-publishing dry run.
7. Publish the first UltraForge prerelease only after signing, recovery, artifact
   naming, and changelog policies are approved.

### Why this change is needed

The existing workflows demonstrate useful build coverage, but they combine
untrusted code execution with elevated permissions and mix routine CI with
package/image/release publication. The proposed split makes the trust boundary
visible, limits credentials, improves reproducibility, and produces artifacts
that users can trace to a specific commit or release.

## 11. Repository settings and companion decisions

These settings are not files requested by this plan, but the proposed templates
and workflows depend on them:

- enable private vulnerability reporting;
- decide whether to enable GitHub Discussions for support;
- create and document labels before referencing them in forms;
- protect `main`, require reviewed pull requests, and require stable CI checks;
- protect release tags from deletion or rewriting;
- require approval for release and Pages environments;
- restrict Actions permissions and allowed actions at repository/organization
  level;
- decide whether maintainers require signed commits, signed tags, DCO, or a CLA;
- define who owns firmware, client, release, and security review before adding a
  `CODEOWNERS` file;
- define a production signing-key process that never stores private release keys
  in the repository.

These decisions should be recorded in repository documentation when made. The
plan intentionally does not invent contacts, governance roles, support guarantees,
or signing procedures that the maintainers have not approved.

## 12. Recommended implementation sequence

Implement the proposal in small repository-only pull requests:

1. **Identity and attribution:** rewrite `README.md`, establish the changelog
   boundary, and add `ROADMAP.md`.
2. **Contributor experience:** rewrite `CONTRIBUTING.md`, add issue forms and the
   pull request template, and provision matching labels/settings.
3. **Safe CI foundation:** introduce read-only PR validation and reusable builds,
   then retire the unsafe handlers after successful parallel runs.
4. **Release hardening:** separate toolchain publication, add checksums and
   provenance, define signing/recovery policy, and test draft releases.
5. **Documentation delivery:** decide the canonical docs location and implement
   link checking and optional Pages deployment.

Each pull request should avoid firmware or client source changes. Where a proposed
workflow cannot be made truthful without changing a build script or dependency
manifest, record that as a separately scoped future engineering issue rather than
smuggling a source change into repository setup.

## 13. Completion criteria

The repository-improvement work is complete when:

- the README identifies UltraForge and clearly credits Chameleon Ultra;
- the roadmap distinguishes current support from planned outcomes;
- the changelog visibly separates inherited and UltraForge releases;
- a new contributor can run the same documented checks as CI;
- issue and PR templates collect actionable, privacy-conscious information;
- fork pull requests execute with read-only permissions and without secrets;
- toolchain publication, validation, releases, and docs deployment are separate;
- release artifacts identify their target and commit and include integrity data;
- upstream links are intentional and accurately labeled;
- no project document claims governance, compatibility, security contacts, or
  support that has not actually been established.

