# Contributing

Thanks for helping out! This repository builds and publishes community builds of upstream
[buildah](https://github.com/podman-container-tools/buildah): static binaries, packages and
container images. It holds build and release configuration only. Changes to buildah itself
belong [upstream](https://github.com/podman-container-tools/buildah).

These guidelines apply to everyone, whether a change is written by hand or with the help
of AI tools. Coding agents read the same rules through [`AGENTS.md`](AGENTS.md).

## Reporting a problem

- **Something wrong with our binaries, packages, images or releases**: open an
  [issue](https://github.com/podman-container-tools-community/buildah/issues/new/choose) here.
  Tell us the version, how you installed it (archive, apt, rpm or image) and what you ran.
- **A bug in buildah itself**: check whether it also happens with an official build and, if
  it does, report it upstream.
- **A security issue**: don't open a public issue; follow the
  [security policy](https://github.com/podman-container-tools-community/.github/blob/main/SECURITY.md).

Missing a release, an architecture or a package format? An issue is the right place for
that too.

## What we accept

- Fixes and improvements to the build, packaging, image and workflows.
- New platforms, architectures or package formats.
- Tests and documentation.

We don't accept patches to upstream source code or builds from anything other than the
unmodified upstream release. That is what makes our builds verifiable. Dependency updates
are handled by Renovate.

## Making a change

1. For anything larger than a small fix, open an issue first so we can agree on the
   approach before you spend time on it.
2. Fork the repository and work on a branch.
3. Sign off every commit (`git commit -s`) to certify the
   [Developer Certificate of Origin](https://developercertificate.org/). The DCO check
   fails without it.
4. Open a pull request. Say what you changed, why, and how you tested it, and whether
   you used AI tools (see [AI guidance](#ai-guidance)).

Every pull request builds the newest release of each of the last five minor versions and of the newest minor of every major, runs the tests
against it and lints the repository. You don't need to run anything locally to open a
pull request, but if you want to, [Build and test locally](#build-and-test-locally) has
the commands.

## What reviewers look for

- **Focused changes.** One topic per pull request is quicker to review.
- **The three repositories stay alike.**
  [skopeo](https://github.com/podman-container-tools-community/skopeo),
  [buildah](https://github.com/podman-container-tools-community/buildah) and
  [podman](https://github.com/podman-container-tools-community/podman) are built the same
  way. A change that applies to all three should be made in all three; if you only change
  one, we'll help port it.
- **Pinned dependencies.** Actions by commit SHA, tools in `mise.lock`, C libraries with a
  checksum, so Renovate can keep them current.
- **Tests for new behaviour**, added to the existing bats suites in [`test/`](test).
- **User-facing documentation in [`README.md`](README.md)**, build internals in
  [Development](#development) below.

[Rules](#rules) lists the rules behind these points and [Development](#development)
explains how the build, the tests and the release workflows work. You don't need to read
it all for a small fix.

## Rules

- Work through pull requests; never push to `main`. Sign off every commit
  (`git commit -s`) for the DCO.
- Keep skopeo, buildah and podman equal: same filenames, workflow and step structure,
  script interfaces and wording, differing only where the tool needs it. A change to
  one repository is ported to the other two, one pull request per repository. Each
  repository stays self-contained: no reusable workflows, composite actions or
  templates shared across repositories.
- Never use a cache in a release. Only `ci.yaml` passes `cache: true` to `test.yaml`
  (the C sysroot in the Actions cache); `release.yaml`, `rebuild.yaml` and any new
  workflow that publishes build everything from source, against cache poisoning.
- Pin everything. Actions by commit SHA with a version comment, tools in `mise.lock`,
  C dependencies in `hack/build-sysroot.sh` with a
  `# renovate: datasource=<datasource> depName=<name>` comment above the version line
  (and its sha256 or commit on the line after). Renovate runs on Fridays (Europe/Berlin)
  with a 7-day minimum release age and automerges everything but major updates.
- Runners are `ubuntu-26.04`. zig is pinned in `mise.toml`; the Go version comes from
  the setup action, and an exception there needs a comment with the error it avoids.
- The image is Alpine with BusyBox `sh`; do not add Bash. The binary has no GPG
  signing (verification works), no libsubid and no NSS; these are accepted limitations
  of a static musl build and documented in `README.md`.
- netavark is required at runtime by recent buildah releases: the packages depend on
  it and the image ships Alpine's.
- apt and dnf get the packages through the
  [distribution](https://github.com/podman-container-tools-community/distribution)
  repository, which lists the `.deb` and `.rpm` assets of every release. Don't add an
  apt index or other repository metadata to the releases here; install instructions for
  apt and dnf belong in that repository's `README.md`. Renaming or removing a package
  asset breaks its index there.
- Signing identities are the workflow file at `refs/heads/main`: `release.yaml` for
  `checksums.txt`, `images.yaml` for every image. `release.yaml` and `rebuild.yaml`
  must keep running on `main` only, and images are signed only inside `images.yaml`; a
  signature from another ref or file changes what users have to accept when verifying.
- Pull requests that only change Markdown build nothing (`ci.yaml` skips `test`).
- Keep `README.md` user-facing. Everything for contributors, the rules as well as how
  the build, the tests and the workflows work, belongs in this file. `AGENTS.md` only
  points here and adds notes for coding agents; don't repeat these rules there.

## AI guidance

Using AI tools to help write your pull request is acceptable, but as the author you are
responsible for understanding every change. If you used AI tools to prepare your pull
request, disclose it in the description. Something like "This PR was written in part with
the assistance of generative AI" is enough.

Listing an AI tool as co-author, co-signing commits with an AI tool, or adding an
`Assisted-by`, `Co-developed-by` or similar trailer is not allowed. The `Signed-off-by`
line is yours: it certifies the DCO.

The commit message and the pull request description are how you tell maintainers and
other contributors why a change is made. Don't let AI write the commit message: it tends
to become a wall of text with code-level details that misses the original motivation. A
pull request with such a description is not reviewed until that is fixed.

Don't leave the first review of AI-generated changes to the reviewers. Review and test
them yourself before you open the pull request. Reviewers may ask about AI-assisted code,
and if you can't explain why a change was made, the pull request is closed.

Answer review comments yourself, without AI tools. Reviewers want to talk with you, not
with generated replies. If you don't engage with the reviewers directly, the pull request
is closed.

## Development

How the build, the tests and the release workflows work. Read the parts you need for
your change.

### What this repository is

- Build configuration only, for community builds of upstream
  [buildah](https://github.com/podman-container-tools/buildah). Upstream source is never
  vendored, patched or copied in; it comes from the Go module proxy at the upstream tag
  (see "Trust model" in `README.md`). A change that would alter what gets compiled does
  not belong here.
- One of three sibling repositories built the same way:
  [skopeo](https://github.com/podman-container-tools-community/skopeo),
  [buildah](https://github.com/podman-container-tools-community/buildah) and
  [podman](https://github.com/podman-container-tools-community/podman). The org's
  [`.github`](https://github.com/podman-container-tools-community/.github) repository
  holds the shared community health files (issue templates, code of conduct, security
  policy); each repository has its own `CONTRIBUTING.md`.

### Layout

The workflows check this repository out to `.build/` inside an upstream checkout.

```
.goreleaser.yaml                     build, archive, package and signing configuration
Dockerfile                           image on Alpine; packages cross-installed with apk, no emulation
hack/upstream-releases.sh            upstream releases to build
hack/build-sysroot.sh                static musl libseccomp for both architectures, musl-compat.h
hack/musl-compat.h                   declares basename() for releases before 1.36
hack/generate-sbom.sh                SPDX file for the C libraries in buildah, merged into the archive and image SBOMs
hack/build-image.sh                  builds, pushes and signs the image from built or released binaries
hack/functional-test.sh              runs test/functional.bats and test/signing.bats as root and rootless
hack/image-test.sh                   builds the image from a dist directory, runs test/image.bats
hack/prune-images.sh                 deletes image versions in ghcr.io that no tag needs anymore
test/                                bats tests for the binary and the image
.github/actions/setup/               hide .build/ from Git, install Go and the mise tools, build the sysroot
.github/workflows/test.yaml          build one release, run functional and image tests
.github/workflows/ci.yaml            pull requests: test.yaml for the last five minors and each major
.github/workflows/lint.yaml          pull requests: super-linter
.github/workflows/sync.yaml          schedule and main: tag new releases, dispatch release.yaml on main
.github/workflows/release.yaml       dispatch on main with a version: test.yaml, release, images.yaml, publish
.github/workflows/images.yaml        called by release.yaml and rebuild.yaml: image build, test, push, signing
.github/workflows/rebuild.yaml       weekly and on image changes: rebuild images from released binaries
.github/workflows/prune.yaml         weekly after rebuild.yaml: delete image versions no tag needs
.github/linters/                     actionlint and zizmor configuration for super-linter
packaging/image/                     policy.json, containers.conf, registries.conf and storage.conf for the image
renovate.json                        base image, action, mise tool and libseccomp updates
mise.toml, mise.lock                 zig, goreleaser, syft, cosign and bats, installed with mise
```

### How the build works

- The workflows check out upstream buildah at the release tag into the workspace root
  and this repository into `.build/`. [`.github/actions/setup`](.github/actions/setup/action.yaml)
  hides `.build/` from Git (`.git/info/exclude`), so goreleaser sees a clean upstream
  checkout and takes module path, `go.sum`, tag and completions from it. The goreleaser
  configuration is used from `.build/`.
- goreleaser's `gomod.proxy` then compiles `<module>/cmd/buildah@<tag>` from the Go
  module proxy, verified against sum.golang.org, rather than from the checkout. The
  module path changed from `github.com/containers/buildah` to `go.podman.io/buildah` in
  1.44; both work.
- Releases whose `go.mod` has `replace` directives (listed under "Trust model" in
  `README.md`) cannot be built from the module proxy, which ignores them. The setup action
  detects them and switches to a copy of the configuration with `proxy: false`, which
  builds from the checkout and its `vendor/` directory.
- Before goreleaser runs, the setup action downloads the modules with `go mod download`
  and retries it up to five times, because proxy.golang.org sometimes cuts a download off
  and neither go build nor goreleaser (which retries only its `go get`, on a 404) retries
  that. goreleaser then finds the modules in the module cache.
- buildah needs cgo: rootless re-execution into a user namespace, chroot isolation and
  seccomp are C code. A `CGO_ENABLED=0` build compiles, but rootless commands re-execute
  themselves endlessly and `RUN` steps run without seccomp. So both architectures are
  cross-compiled on one amd64 runner with `zig cc -target <arch>-linux-musl` and linked
  statically (`-linkmode external -extldflags '-static -s'`) against a static libseccomp
  that [`hack/build-sysroot.sh`](hack/build-sysroot.sh) builds with zig, too.
- Per-architecture build settings (`CC`, `PKG_CONFIG_LIBDIR=$SYSROOT/<arch>/lib/pkgconfig`)
  are templated `env` entries in `.goreleaser.yaml`
  (`{{- if and (eq .Os "linux") (eq .Arch "amd64") }}...`), not `overrides`.
- Dependencies use what musl 1.2.4 removed: go-sqlite3 the `*64` functions
  (`-D_LARGEFILE64_SOURCE`), and containers/storage before buildah 1.36 `basename()`
  without including `libgen.h`, so for releases before 1.36
  [`hack/musl-compat.h`](hack/musl-compat.h) is included into every C file.
- Every release is built with the newest stable Go, not the version in upstream's
  `go.mod`, with `GOTOOLCHAIN=local`. Exceptions for releases whose pinned dependencies
  break with the newest Go are listed in the `setup-go` step of
  [`.github/actions/setup`](.github/actions/setup/action.yaml): 1.44.x uses Go 1.26.
- Build tags follow upstream's Makefile for what works in a static binary: `seccomp`,
  `apparmor`, `systemd` (pure Go in buildah: it only makes `--cgroup-manager` default to
  `systemd` on hosts that run systemd, as the distributions' builds do),
  `containers_image_openpgp` (pure-Go OpenPGP instead of gpgme),
  `exclude_graphdriver_btrfs` and `exclude_graphdriver_devicemapper` (needed for older
  releases).
- The upstream commit and build time are passed with `-X main.GitCommit` and
  `-X main.buildInfo`, as upstream's Makefile does, so `buildah version` shows them.
- `-s` in the linker flags strips the binaries. That also strips the build paths of the
  libseccomp objects, which is what keeps builds bit-for-bit reproducible, also against
  a cached sysroot; do not remove it.
- The image is built by [`hack/build-image.sh`](hack/build-image.sh) from the binaries
  goreleaser built (or, for rebuilds, the released archives) and `packaging/image/`,
  with Docker buildx for both architectures, then signed with cosign. The same script
  builds the image for the tests, so the image build is exercised on every pull request.
- The release is signed keyless with cosign through GitHub OIDC: the checksum file
  (`checksums.txt.sigstore.json`) and the images. A GitHub build provenance attestation
  is created for every file in `checksums.txt`. The deb and rpm packages are also signed
  with the GPG key from the repository secrets.
- SBOMs: goreleaser runs syft on every archive (`<archive>.sbom.json`), and
  `hack/build-image.sh` builds the image with `--sbom=true` (BuildKit's syft scanner).
  syft sees the Go modules but not the C code linked into `buildah`, so
  [`hack/generate-sbom.sh`](hack/generate-sbom.sh) (a goreleaser before hook) writes
  `static-libraries.spdx.json` with musl (from zig), libseccomp (from the sysroot) and SQLite (bundled by go-sqlite3), reading each version from what the
  build uses. It goes into the archive and into the image under `/usr/share/sbom/buildah/`;
  syft's sbom-cataloger merges it into both SBOMs (goreleaser needs `+sbom-cataloger`,
  BuildKit's scanner enables it by default). Archives of earlier releases have none, so
  their rebuilt images have none either.

### Build and test locally

Tools come from [mise](https://mise.jdx.dev): `mise install` reads
[`mise.toml`](mise.toml) and [`mise.lock`](mise.lock), which pin zig, goreleaser, syft,
cosign and bats with their download checksums. Go is not in mise, because its version
depends on the release being built. Run the `hack/` scripts with mise activated or
through `mise exec --`.

Build a release as described in "Reproduce locally" in `README.md`. Then, from the
upstream checkout:

```sh
mise exec -C .build -- .build/hack/functional-test.sh dist/buildah_linux_amd64_v1/buildah localhost:5000
mise exec -C .build -- .build/hack/image-test.sh dist
```

`functional-test.sh` runs as root and rootless and needs a plain-HTTP registry
(`docker run -d -p 5000:5000 registry:3`), network access to quay.io, sudo, runc or
crun, netavark, jq, `curl`, gpg, `newuidmap`/`newgidmap` and a subordinate ID range for
the current user; the "Prepare host" step in [`test.yaml`](.github/workflows/test.yaml)
sets that up on Ubuntu. `image-test.sh` needs Docker with buildx. On Ubuntu 24.04 and
newer, rootless tests need `sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0`.

[`lint.yaml`](.github/workflows/lint.yaml) runs super-linter on pull requests:
shellcheck, shfmt, hadolint, actionlint, zizmor, gitleaks, codespell, textlint,
EditorConfig, JSON, Renovate config and `goreleaser check`. Shell scripts use two-space
indentation ([`.editorconfig`](.editorconfig)) and `set -euo pipefail`.

### Tests

[`test.yaml`](.github/workflows/test.yaml) builds one release without publishing and
runs the [bats-core](https://github.com/bats-core/bats-core) suites, each case reported
in TAP:

- [`test/functional.bats`](test/functional.bats), through
  [`hack/functional-test.sh`](hack/functional-test.sh) against the amd64 binary, as root
  and rootless: `from`, `run` and `build` with chroot and OCI isolation (checking that
  seccomp confines `RUN`), overlay storage, `commit`, `push`, `pull`, a multi-platform
  `build --manifest` with `manifest push --all`, and `unshare`.
- [`test/signing.bats`](test/signing.bats) follows it: `pull` and `from` verify a GPG
  (simple signing) signature through a `policy.json`, and `push --sign-by` fails with a
  clear error.
- [`hack/image-test.sh`](hack/image-test.sh) builds the image from the same binary and
  runs [`test/image.bats`](test/image.bats): `build` in it as root and as the rootless
  `build` user, from a Git URL and with a short image name.

Conventions:

- One `@test` per check. [`test/helpers.bash`](test/helpers.bash) has `expect_output`;
  there is no bats-assert.
- Use `run --separate-stderr` when the output is parsed (jq, `expect_output`):
  containers/storage logs warnings to stderr on some kernels.
- The images have BusyBox `sh` only, no Bash: commands inside the image run with
  `sh -c`.
- Tests run on amd64 only, inside the single `build` job of `test.yaml`. arm64 is built
  and checked to be static, but not tested; do not add arm64 or separate test jobs. New
  tests go into the existing suites or that job.
- Upstream's own integration tests are not run: they need upstream's CI VMs and, for
  older releases, registry content that changed since.

### CI and release workflows

- [`ci.yaml`](.github/workflows/ci.yaml) runs `test.yaml` on pull requests for the
  newest release of the last five minor versions and of the newest minor of every major. Its `fail` job is the single required check: it
  is skipped when everything passed (which counts as passed) and fails when a job failed
  or was cancelled. Keep it that way; do not make it run always.
- [`sync.yaml`](.github/workflows/sync.yaml) runs every 6 hours, on every push to `main`
  and on demand. For every upstream release (from
  [`hack/upstream-releases.sh`](hack/upstream-releases.sh), `v1.26.3` and newer: 1.26.0
  to 1.26.2 vendor a libseccomp-golang older than v0.10.0, which does not compile against
  libseccomp 2.6) that has no published release here yet, it creates the tag on the
  repository's first commit (if missing) and dispatches
  [`release.yaml`](.github/workflows/release.yaml) on `main` with the version as input,
  newest first, at most `MAX_RELEASES_PER_RUN` per run
  (repository variable, default 10). Only a 404 counts as "no release" or "no tag"; any
  other API error stops the run, so a flaky API never starts a second release.
- `release.yaml` runs on `main` only (it fails on any other ref, before the build) and
  takes the upstream tag as `version` input, so every release is built by the current
  pipeline and signed as `release.yaml@refs/heads/main`. The release's tag never moves
  and carries no pipeline state; the pipeline commit is in the release notes
  (`PIPELINE_COMMIT`). It runs `test.yaml` first, then creates the draft release with
  binaries, packages, signatures and attestations, calls `images.yaml`
  for the images on `ghcr.io` and publishes the release only when those are pushed.
  Image tags: `vX.Y.Z` and `vX.Y.Z-immutable` always, `vX.Y` for the newest release of a
  minor, `vX` for the newest release of a major and `latest` for the newest upstream
  release, all by version. The `latest` rule also makes a release GitHub's latest. Both
  are decided right before they are applied (`hack/build-image.sh` before the push, the
  `publish` job before publishing), never at the start of a run: a run still going when
  upstream releases a newer version must not move them back to its own.
  `vX.Y.Z-immutable` is pushed only by the release itself and never moves: it is a copy
  of the signed manifest list, made after the signature, so a retried run finds a signed
  tag and keeps it. Its last job, `distribution`, starts `publish.yaml` in the
  [distribution repository](https://github.com/podman-container-tools-community/distribution)
  with a token of the organization's GitHub App (secrets `APP_AUTOMATION_CLIENT_ID` and
  `APP_AUTOMATION_PRIVATE_KEY`, permission `actions: write` on that repository only), so
  apt and dnf get the release within minutes. If it fails, the release is still
  published and the distribution repository's schedule picks it up later.
- [`images.yaml`](.github/workflows/images.yaml) (`workflow_call`) builds, tests, pushes
  and signs the images of one release from its archives, verified against the
  cosign-signed `checksums.txt`, with the current `Dockerfile`. `release.yaml` calls it
  with `immutable: true` and the archives as an Actions artifact (the release is still a
  draft), then publishes the release; `rebuild.yaml` calls it per release. One caller
  file means one signing identity for every image: `images.yaml@refs/heads/main`; it
  fails when called on any other ref. The archives are downloaded by their exact names
  and have to be listed in the verified `checksums.txt`.
- [`rebuild.yaml`](.github/workflows/rebuild.yaml) rebuilds images without a new release:
  weekly for the newest release of the last five minors and of each major, after a merge to `main` that changes the
  `Dockerfile`, `packaging/image` or `hack/build-image.sh`, and on demand. It only lists
  the releases and calls `images.yaml` for each, which updates every tag of that release
  except `vX.Y.Z-immutable`. No toolchain is involved.
- [`prune.yaml`](.github/workflows/prune.yaml) runs `hack/prune-images.sh` six hours
  after the weekly rebuild. It keeps every package version reachable from a tag other
  than the `sha256-<digest>` referrers tags (cosign signatures and GitHub attestations;
  ghcr.io has no referrers API): the tagged manifest list, its children and their
  referrers. It deletes the rest once it is seven days old, mostly manifest lists that
  rebuilds replaced, with their signatures. A manual run only lists what it would delete
  unless `dry_run` is false. Deleted versions can be restored for 30 days.
- `sync.yaml`, `rebuild.yaml` and `prune.yaml` do nothing until the repository variable
  `RELEASES_ENABLED` is `true`, so pull requests can be merged without creating tags or
  releases. Setting that variable and starting releases by hand is the maintainer's
  call:

  ```sh
  gh workflow run release.yaml --ref main -f version=v1.46.0
  gh workflow run rebuild.yaml -f version=v1.46.0   # or -f all=true
  ```

- GitHub's releases API sometimes answers with empty or truncated pages.
  `hack/upstream-releases.sh` retries and accepts the list only if it contains upstream's
  latest release and reaches back to `MIN_VERSION`; keep that check. The symptom of a
  bad list is "Matrix vector 'version' does not contain any values".

## Code of Conduct

Everyone taking part is expected to follow our
[Code of Conduct](https://github.com/podman-container-tools-community/.github/blob/main/CODE_OF_CONDUCT.md).
