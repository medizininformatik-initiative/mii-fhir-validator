#!/bin/bash
# Checks values that must stay identical across files (see AGENTS.md, "Keep in sync"):
#   1. IG packages: validator/Dockerfile IG_LIST = docs/overview.md table; .env.default does not
#      set IG_PARAMS (it would replace the image's list and so pin the KDS line, #31)
#   2. Image tag:   both validator services in docker-compose.yml = image refs in README.md, docs/use.md;
#      the tag ends in the KDS line of validator/Dockerfile (ARG KDS_LINE), e.g. 0.1.0-kds2026
#   3. Terminology BOM: exact version in scripts/terminology/package.json = docs/overview.md table
#   4. SNOMED CT release name: docker-compose.yml = CI workflows = snomed-ct-release/README.md
#   5. Base images: every FROM in validator/Dockerfile names a tag and a digest (#42)
# docs/overview.md also pins an image tag for the 2026 IG set on purpose; it is not checked.

set -uo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
failed=0

ok() { echo "ok:   $1"; }
bad() { echo "FAIL: $1"; failed=1; }

# 1. IG packages (same packages, same versions, same order)
dockerfile_igs="$(awk '/^ARG IG_LIST=/{f=1} f{print} f && /"$/ && !/^ARG IG_LIST=/{exit}' validator/Dockerfile |
  grep -oE -- '-ig [^ "\\]+' | sed 's/^-ig //')"
docs_igs="$(grep -E '^\| `de\.[^`]+` \| `[^`]+` \|' docs/overview.md | sed -E 's/^\| `([^`]+)` \| `([^`]+)` \|.*/\1#\2/')"

if [[ -z "$dockerfile_igs" ]]; then
  bad "no IG packages found in ARG IG_LIST of validator/Dockerfile"
elif [[ "$(sort <<<"$dockerfile_igs")" != "$(sort <<<"$docs_igs")" ]]; then
  bad "IG table in docs/overview.md differs from IG_LIST (< Dockerfile, > docs):"
  diff <(sort <<<"$dockerfile_igs") <(sort <<<"$docs_igs") | sed 's/^/      /'
else
  ok "IG table in docs/overview.md = IG_LIST ($(wc -l <<<"$dockerfile_igs" | tr -d ' ') packages)"
fi
# An active IG_PARAMS in .env.default is copied into every .env and silently keeps its IG list
# when the image's KDS line changes (#31). Only a commented-out example is allowed.
if grep -qE '^[[:space:]]*(export[[:space:]]+)?IG_PARAMS=' .env.default; then
  bad ".env.default sets IG_PARAMS; keep it commented out so the image's KDS line applies (#31)"
else
  ok ".env.default does not set IG_PARAMS"
fi

# 2. Image tag
kds_line="$(sed -nE 's/^ARG KDS_LINE=([0-9]{4})$/\1/p' validator/Dockerfile)"
image_re='ghcr\.io/medizininformatik-initiative/mii-fhir-validator:[A-Za-z0-9._-]+'
compose_tags="$(grep -oE "$image_re" docker-compose.yml | sed 's/.*://' | sort -u)"
compose_count="$(grep -cE "$image_re" docker-compose.yml)"
if [[ -z "$kds_line" ]]; then
  bad "validator/Dockerfile has no ARG KDS_LINE=<year> (#31)"
elif [[ "$compose_count" -ne 2 || "$(wc -l <<<"$compose_tags" | tr -d ' ')" -ne 1 ]]; then
  bad "docker-compose.yml must reference one image tag in both validator services, found: $(echo $compose_tags) ($compose_count refs)"
else
  # Releases up to 0.0.1-alpha.10 predate the line suffix; every later tag ends in -kds<line>.
  if [[ "$compose_tags" == *-kds"$kds_line" || "$compose_tags" =~ ^0\.0\.1-alpha\.([1-9]|10)$ ]]; then
    ok "docker-compose.yml image tag $compose_tags (both validator services, KDS line $kds_line)"
  else
    bad "docker-compose.yml image tag $compose_tags does not end in -kds$kds_line (ARG KDS_LINE in validator/Dockerfile)"
  fi
  docs_ok=1
  for f in README.md docs/use.md; do
    # The floating line tag (kds2026) may be documented next to the pinned one.
    other="$(grep -oE "$image_re" "$f" | sed 's/.*://' | sort -u | grep -vxF -e "$compose_tags" -e "kds$kds_line")"
    if [[ -n "$other" ]]; then
      bad "$f references image tag(s) $(echo $other), expected $compose_tags or kds$kds_line"
      docs_ok=0
    fi
  done
  [[ $docs_ok -eq 1 ]] && ok "image refs in README.md and docs/use.md = $compose_tags / kds$kds_line"
fi

# 3. Terminology BOM
bom_pkg='@mii-termserv/de.medizininformatikinitiative.kerndatensatz.terminology.bill-of-materials'
bom_version="$(jq -r --arg p "$bom_pkg" '.dependencies[$p] // empty' scripts/terminology/package.json)"
docs_bom="$(grep -F "| \`$bom_pkg\` |" docs/overview.md | sed -E 's/.*\| `([^`]+)` \|$/\1/')"
if [[ -z "$bom_version" ]]; then
  bad "BOM dependency missing in scripts/terminology/package.json"
elif [[ ! "$bom_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.-]+)?$ ]]; then
  bad "BOM version '$bom_version' in scripts/terminology/package.json is not an exact version"
elif [[ "$bom_version" != "$docs_bom" ]]; then
  bad "BOM version: package.json $bom_version, docs/overview.md '${docs_bom}'"
else
  ok "terminology BOM $bom_version (package.json = docs/overview.md)"
fi

# 4. SNOMED CT release directory name
snomed="$(grep -ohE 'SnomedCT_InternationalRF2_PRODUCTION_[0-9]{8}T[0-9]{6}Z' \
  docker-compose.yml .github/workflows/build.yml .github/workflows/ci-blaze.yml .github/workflows/snomed-cache.yml \
  snomed-ct-release/README.md | sort -u)"
for f in docker-compose.yml .github/workflows/build.yml .github/workflows/ci-blaze.yml .github/workflows/snomed-cache.yml; do
  grep -qE 'SnomedCT_InternationalRF2_PRODUCTION_[0-9]{8}T[0-9]{6}Z' "$f" || bad "$f does not name the SNOMED CT release"
done
if [[ "$(wc -l <<<"$snomed" | tr -d ' ')" -ne 1 ]]; then
  bad "SNOMED CT release names differ: $(echo $snomed)"
else
  ok "SNOMED CT release $snomed"
fi

# 5. Base images: image:tag@sha256:<64 hex> on every FROM, so a rebuild of the same commit gets
# the same base (Renovate updates the digests). A FROM naming an earlier stage is fine.
stages=" "
unpinned=""
from_count=0
while read -r _ image rest; do
  while [[ "$image" == --* ]]; do read -r image rest <<<"$rest"; done # FROM --platform=… image
  from_count=$((from_count + 1))
  # The tag is in the last path component (a registry port such as host:5000/ is not a tag).
  if [[ "$stages" != *" $image "* && ! "$image" =~ ^([^@]*/)?[^/@:]+:[^/@:]+@sha256:[0-9a-f]{64}$ ]]; then
    unpinned+=" $image"
  fi
  if [[ "$rest" =~ ^[Aa][Ss][[:space:]]+([^[:space:]]+) ]]; then stages+="${BASH_REMATCH[1]} "; fi
done < <(grep -iE '^FROM[[:space:]]' validator/Dockerfile)
if [[ "$from_count" -eq 0 ]]; then
  bad "no FROM found in validator/Dockerfile"
elif [[ -n "$unpinned" ]]; then
  bad "base images in validator/Dockerfile without tag@sha256 digest:$unpinned"
else
  ok "base images in validator/Dockerfile pinned by digest ($from_count FROM)"
fi

exit "$failed"
