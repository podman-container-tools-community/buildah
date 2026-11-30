# AGENTS.md

This repository builds and publishes community builds of upstream
[buildah](https://github.com/podman-container-tools/buildah): static binaries, packages and
container images. It holds build and release configuration only.

Humans and agents follow the same rules. Read [`CONTRIBUTING.md`](CONTRIBUTING.md) before
making any change and follow it, in particular:

- [Rules](CONTRIBUTING.md#rules)
- [AI guidance](CONTRIBUTING.md#ai-guidance)
- [How the build works](CONTRIBUTING.md#how-the-build-works)
- [Build and test locally](CONTRIBUTING.md#build-and-test-locally)
- [Tests](CONTRIBUTING.md#tests)
- [CI and release workflows](CONTRIBUTING.md#ci-and-release-workflows)

## Agent-specific notes

- Ask for clarification only when the intended change, or its effect on releases and
  signing, cannot be inferred from the request and the repository.
- Port a change to skopeo, buildah and podman, one pull request per repository.
- When build, test or workflow behaviour changes, update `CONTRIBUTING.md`, not this
  file and not `README.md`.
- Do not add yourself as a co-author or add any assisted-by, co-developed-by or similar
  trailer to commits.
- Leave the commit message and replies to review comments to the human author, and
  remind them to disclose AI use in the pull request description.
