# Use

## Starting the Service

For validation against the **2026 MII Core Data Set IGs**, use release **`v0.0.1-alpha.10`** (Docker image tag `0.0.1-alpha.10`). Later releases carry the KDS release line in the image tag (`<version>-kds2026`, or the floating `kds2026`); see [Selecting the KDS Release Line](overview.md#selecting-the-kds-release-line), and [Pre-configured Implementation Guides](overview.md#pre-configured-implementation-guides) for the complete package list and the agreed microbiology and ICU version exceptions.

Leave `IG_PARAMS` unset in `.env` so the image tag alone selects the IGs. If your `.env` was copied from an older `.env.default`, comment out its `IG_PARAMS` line.

### Blaze Profile (Default)

Start the FHIR Validator with the local Blaze terminology server:

```bash
docker compose up -d
```

### Ontoserver Profile (Alternate)

Use the ontoserver profile by setting `COMPOSE_PROFILES` to `ontoserver` in `.env` before first start (else run a `docker compose down` before).

After that start the FHIR Validator with the MII Ontoserver via nginx proxy (requires client certificates in `nginx/certs/`):

```bash
docker compose up -d
```

### Loading Terminology Resources into Blaze

Release `v0.0.1-alpha.10` uses **MII terminology BOM `2026.8.25`** for the 2026 CDS setup. See [Terminology for the 2026 Release](overview.md#terminology-for-the-2026-release) for the package and version.

After starting Blaze for the first time, upload the required MII terminology packages:

```bash
# Download terminology packages (CodeSystems, ValueSets)
./scripts/terminology/get-mii-terminology.sh install

# Wait for Blaze to be ready, then upload:
./scripts/terminology/upload-terminology.sh
```

When upgrading an existing checkout to this release, run `./scripts/terminology/get-mii-terminology.sh update` before uploading the terminology again. This updates the locally generated `package-lock.json` to match the BOM version pinned in `scripts/terminology/package.json`.

Without this step, terminology-dependent validation (CodeSystem lookups, ValueSet bindings) will fail.

## Validating a FHIR Resource

The validator exposes a single validation endpoint on port `8080`, plus `GET /health` and `GET /openapi.json`. All other endpoints of the FHIR Validator CLI server are blocked (see [Exposed Endpoints](configuration.md#exposed-endpoints)).

### Endpoint

```
POST http://localhost:8080/validateResource
```

### Headers

| Header | Values |
|---|---|
| `Content-Type` | `application/fhir+json` or `application/fhir+xml` |
| `Accept` | `application/fhir+json` or `application/fhir+xml` (optional, defaults to JSON) |

### Example – JSON

```bash
curl -X POST http://localhost:8080/validateResource \
  -H "Content-Type: application/fhir+json" \
  -H "Accept: application/fhir+json" \
  -d @patient-example.json
```

### Example – XML

```bash
curl -X POST http://localhost:8080/validateResource \
  -H "Content-Type: application/fhir+xml" \
  -H "Accept: application/fhir+xml" \
  -d @patient-example.xml
```

The validator returns an `OperationOutcome` resource with validation results.

## Using a Custom HTTP Terminology Server

To connect to any HTTP terminology server, set `TX_SERVER` to an `http://` URL. The container entrypoint script detects this at startup and automatically generates the required `allowHttp` configuration for that URL:

```bash
docker run -d -p 8080:8080 \
  -e TX_SERVER=http://my-terminology-server:8080/fhir \
  --network your-network \
  ghcr.io/medizininformatik-initiative/mii-fhir-validator:0.0.1-alpha.10
```

## Loading Additional Implementation Guides

To load IGs in addition to the default MII IGs, set `ADDITIONAL_IG_PARAMS` in `.env` (see [Configuration](configuration.md#additional-ig-params)):

```bash
ADDITIONAL_IG_PARAMS="-ig hl7.fhir.us.cqfmeasures#5.0.0"
```

Local IG packages from the `igs/` directory work the same way:

```bash
ADDITIONAL_IG_PARAMS="-ig /igs/your-package-2026.0.0.tgz"
```

For multiple IGs:

```bash
ADDITIONAL_IG_PARAMS="-ig /igs/package1.tgz -ig /igs/package2.tgz"
```

To **replace** the default MII IGs instead, set `IG_PARAMS`. It must then list every IG you need, the MII IGs included; IGs that are left out are not loaded. The list then stays the same in every image, so a new image of another KDS line no longer changes the IGs.

## Offline Operation

The pre-built image contains the full FHIR package cache for all default MII IGs baked in at build time. This includes all IG dependencies. No internet access is required at runtime when using the default configuration.

SNOMED CT release files must still be present in `snomed-ct-release/` for Blaze to start (see [snomed-ct-release/README.md](../snomed-ct-release/README.md)).

### Custom IGs

If you add IGs beyond the defaults via `ADDITIONAL_IG_PARAMS` (or replace the list via `IG_PARAMS`), they and their dependencies are resolved at startup and may require internet access. This also applies to a local `.tgz` from `igs/`: its dependencies must be in the package cache. To pre-cache them, run the validator once while online:

```bash
docker compose up -d
# Wait for the validator to finish downloading packages:
docker compose logs -f validator
# Once ready:
docker compose down
```

The `fhir-package-cache` Docker volume persists the cache across container restarts and will be available for subsequent offline use.
