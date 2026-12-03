# Overview

## Purpose

This repository publishes a **Docker image** of the [HL7 FHIR Validator CLI](https://confluence.hl7.org/spaces/FHIR/pages/35718580/Using+the+FHIR+Validator) pre-configured for the [Medical Informatics Initiative (MII)](https://www.medizininformatik-initiative.de/). The image contains only the validator and the pre-cached MII IGs. **A terminology server must be provided separately** and pointed to via the `TX_SERVER` environment variable.

The published image provides:

- The FHIR Validator CLI exposed as an HTTP service
- Pre-configured and pre-cached MII Implementation Guides
- HTTP terminology server support (`allowHttp` auto-configured from `TX_SERVER`)
- Configurable via environment variables (`TX_SERVER`, `IG_PARAMS`, `JAVA_OPTS`, …)

This repository also provides a **`docker-compose.yml`** as a convenience setup for local development and offline use. It bundles a [Blaze](https://samply.github.io/blaze/) FHIR server as a local terminology service, and an optional nginx reverse proxy for authenticated access to the MII Ontoserver.

> **In short:** run the published image standalone if you already have a terminology server. Use `docker compose` from this repo if you need a complete local setup.

## Architecture

The `docker-compose.yml` in this repository offers two deployment profiles:

### Blaze Profile (Default – Local Development)

The validator runs alongside a local [Blaze](https://samply.github.io/blaze/) FHIR server that acts as the terminology service. Blaze is loaded with LOINC and SNOMED CT support and communicates with the validator over plain HTTP inside the Docker network.

```
┌─────────────────────────────────────────────────┐
│  Docker Network (fhir-network)                  │
│                                                 │
│  ┌──────────────────┐    HTTP     ┌───────────┐ │
│  │  FHIR Validator  │ ──────────► │   Blaze   │ │
│  │  :8080           │   TX calls  │   :8080   │ │
│  └──────────────────┘             └───────────┘ │
│         ▲  (→ host:8080)          (→ host:8082) │
└─────────┼───────────────────────────────────────┘
          │  POST /validateResource
     Client (localhost:8080)
          │  [Blaze FHIR API also accessible at localhost:8082]
```

### Ontoserver Profile (MII SU-TermServ)

The validator connects to an nginx reverse proxy that authenticates to the MII SU-TermServ (`ontoserver.mii-termserv.de`) using mTLS client certificates.

```
┌──────────────────────────────────────────────────────────────┐
│  Docker Network (fhir-network)                               │
│                                                              │
│  ┌──────────────────┐    HTTP     ┌───────────────────────┐  │
│  │  FHIR Validator  │ ──────────► │  nginx (mTLS proxy)   │  │
│  │  :8080           │             │  :80                  │  │
│  └──────────────────┘             └───────────────────────┘  │
│           ▲                                  │ HTTPS + cert  │
└───────────┼──────────────────────────────────┼───────────────┘
            │                                  ▼
       Client                  ontoserver.mii-termserv.de
```

## Pre-configured Implementation Guides

The Docker image ships with a set of MII IGs and their dependencies pre-cached at build time.

### Selecting the KDS Release Line

Each image bundles the IGs of one **MII Core Data Set (CDS / KDS) release line**, and its tag says which one. Releases after `v0.0.1-alpha.10` are published only with the line in the tag:

| Image tag | Meaning |
| --- | --- |
| `<version>-kds2026`, e.g. `0.0.1-alpha.11-kds2026` | One release, 2026 IGs. Pin this for reproducible validation; update the version deliberately. |
| `kds2026` | Moves to every new release of the 2026 line: validator and image updates, never the IGs of another line. |
| `<major>.<minor>-kds2026`, `<major>-kds2026` | From the first non-prerelease version on: moves within that version range of the 2026 line. |

There is no `latest` tag and no tag without the line, so updating the image never switches the IG set of another line by accident. A 2027 line (`kds2027`) is planned; its package set and the support period of the 2026 line are not decided yet ([#31](https://github.com/medizininformatik-initiative/mii-fhir-validator/issues/31)). `docker image inspect` shows the line of a local image in the label `de.medizininformatik-initiative.kds-line`.

Images up to and including `0.0.1-alpha.10` carry no line in the tag; they contain the 2026 IGs listed below.

::: warning An IG_PARAMS setting overrides the line
`IG_PARAMS` replaces the image's IG list, so a `.env` that sets it keeps that list in every image, whatever the tag says. `.env.default` up to `v0.0.1-alpha.10` set `IG_PARAMS` to the full 2026 list; if your `.env` was copied from it, comment that line out. To add IGs to the line's list, use [`ADDITIONAL_IG_PARAMS`](configuration.md#additional-ig-params).
:::

### Validating the 2026 MII Core Data Set

Use the image tag **`kds2026`**, or a pinned `<version>-kds2026`, to validate against the **2026 KDS Implementation Guides**:

```yaml
image: ghcr.io/medizininformatik-initiative/mii-fhir-validator:kds2026
```

For the 2026 release line, it was agreed to **pre-apply the microbiology IG from the 2027 release line** and **keep ICU on its 2025 version**. Accordingly, this validator release includes microbiology `2027.0.0-ballot2` and ICU `2025.0.4`. These are intentional exceptions to the 2026 package versions. The consent IG is included at `2026.0.1-rc-4`.

The following table lists all explicitly configured IG packages in `v0.0.1-alpha.10`; transitive dependencies are also cached in the image.

| Package | Version |
| --- | --- |
| `de.basisprofil.r4` | `1.5.4` |
| `de.medizininformatikinitiative.kerndatensatz.meta` | `2026.0.0` |
| `de.medizininformatikinitiative.kerndatensatz.base` | `2026.0.1` |
| `de.medizininformatikinitiative.kerndatensatz.laborbefund` | `2026.0.3` |
| `de.medizininformatikinitiative.kerndatensatz.medikation` | `2026.0.1` |
| `de.medizininformatikinitiative.kerndatensatz.consent` | `2026.0.1-rc-4` |
| `de.medizininformatikinitiative.kerndatensatz.bildgebung` | `2026.0.0` |
| `de.medizininformatikinitiative.kerndatensatz.biobank` | `2026.0.1` |
| `de.medizininformatikinitiative.kerndatensatz.molgen` | `2026.0.4` |
| `de.medizininformatikinitiative.kerndatensatz.onkologie` | `2026.0.3` |
| `de.medizininformatikinitiative.kerndatensatz.patho` | `2026.0.2` |
| `de.medizininformatikinitiative.kerndatensatz.icu` | `2025.0.4` |
| `de.medizininformatikinitiative.kerndatensatz.dokument` | `2026.0.1` |
| `de.medizininformatikinitiative.kerndatensatz.mikrobiologie` | `2027.0.0-ballot2` |
| `de.medizininformatikinitiative.kerndatensatz.mtb` | `2026.0.1` |
| `de.medizininformatikinitiative.kerndatensatz.pros` | `2026.7.0` |
| `de.medizininformatikinitiative.kerndatensatz.seltene` | `2026.0.1` |

The release configuration is recorded in:

- [`validator/Dockerfile` at `v0.0.1-alpha.10`](https://github.com/medizininformatik-initiative/mii-fhir-validator/blob/v0.0.1-alpha.10/validator/Dockerfile) — `ARG IG_LIST` defines the IGs baked into the image.

The image loads this list at startup unless `IG_PARAMS` is set (see the warning above).

### Terminology for the 2026 Release

Release `v0.0.1-alpha.10` pins the MII terminology bill of materials (BOM) to **`2026.8.25`**:

| Package | Version |
| --- | --- |
| `@mii-termserv/de.medizininformatikinitiative.kerndatensatz.terminology.bill-of-materials` | `2026.8.25` |

The BOM selects the terminology packages downloaded for the local Blaze terminology server. It is configured separately from the IG package list in [`scripts/terminology/package.json` at `v0.0.1-alpha.10`](https://github.com/medizininformatik-initiative/mii-fhir-validator/blob/v0.0.1-alpha.10/scripts/terminology/package.json), using an exact version without a `^` range.

Terminology package versions are distinct from the IG versions above. For example, this BOM includes ICU terminology `2026.0.2-suts.2` and microbiology-2027 terminology `2027.0.0-alpha.5-suts.2`; the configured IGs remain ICU `2025.0.4` and microbiology `2027.0.0-ballot2`.

These terminology resources are downloaded and uploaded to Blaze separately from the validator image. Follow [Loading Terminology Resources into Blaze](use.md#loading-terminology-resources-into-blaze) to install them. The BOM does not configure an external terminology server such as the MII Ontoserver.
