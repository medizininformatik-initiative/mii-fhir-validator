---
name: release
description: Prepare a mii-fhir-validator release or IG version bump — update the IG list in all synced places, bump the image tag in compose and docs, check the terminology BOM pin, draft release notes, then hand the tag and push commands to the user. Use when the user asks to "prepare a release", "release vX", "bump the IG versions", "update the IGs for the 2027 KDS" or "cut alpha.N".
---

# Release

The agent prepares the files; the **user** commits, tags and pushes (AGENTS.md → Git policy).
Pushing a `v*.*.*` tag runs `build.yml` (multi-arch image to GHCR) and `release.yml` (draft
GitHub release, prerelease if the version contains `-`). The Git tag has no line suffix
(`v0.0.1-alpha.11`); the image tags carry the KDS line from `ARG KDS_LINE` in
`validator/Dockerfile` (#31): `0.0.1-alpha.11-kds2026` and the floating `kds2026`, no `latest`
(`.github/actions/image-tags`).

## A. IG version bump (`chore(packages): …`)

1. Get the target versions from the user (or the issue). Never guess package versions.
2. Update `ARG IG_LIST` in `validator/Dockerfile`. `.env.default` holds no IG list (#31).
   If the IGs move to another KDS release line, that is a new line, not a bump: ask the user
   (`KDS_LINE`, tags and the old line's support are #31 decisions).
3. Update the IG table in `docs/overview.md` and note intentional exceptions (e.g. an IG from
   another release line), like the existing text does.
4. Check: `make check-sync` (IG_LIST = docs table, no `IG_PARAMS` in `.env.default`, BOM pin,
   image tags).
5. If the terminology BOM changes, pin it exactly in `scripts/terminology/package.json`
   (no `^`) and update the BOM table in `docs/overview.md`.

## B. Release prep (`chore(release): prepare vX.Y.Z` / `docs(release): …`)

1. Version: latest with `git describe --tags --abbrev=0`; confirm the new one with the user.
2. Replace the old image tag in both validator services of `docker-compose.yml` and in
   `docs/use.md` / `docs/overview.md` with the new one: version without `v`, plus
   `-kds<KDS_LINE>` (e.g. `0.0.1-alpha.11-kds2026`):
   `grep -n '<old-version>' docker-compose.yml docs/*.md README.md`. Prose about images up to
   `0.0.1-alpha.10` (no line suffix) stays.
3. Update version-specific links in `docs/overview.md` (`blob/vX.Y.Z/...`).
4. `make check` (includes `check-sync`); if the stack runs, `make test`.
5. Draft release notes (Docker pull line, IG/BOM changes, features, fixes) from
   `git log --oneline <prev-tag>..HEAD`.
6. Hand over: diff summary, proposed commit message, and the commands for the user to run
   after merging to `main`:
   ```
   git tag vX.Y.Z
   git push origin vX.Y.Z
   ```
   Then, once `build.yml` has finished for the tag: check that the draft release has the two
   SBOM assets (`mii-fhir-validator-X.Y.Z-kds2026-linux-amd64.spdx.json`,
   `…-linux-arm64.spdx.json`; `gh release view vX.Y.Z --json assets -q '.assets[].name'`),
   review it and publish it.
