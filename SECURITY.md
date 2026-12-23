# Security Policy

## Reporting a Vulnerability

Please report vulnerabilities privately through GitHub: **Security → Report a vulnerability** in
this repository. Do not open a public issue for them.

Vulnerabilities in the bundled components belong upstream as well:

- HL7 FHIR Validator (`validator_cli.jar`): [hapifhir/org.hl7.fhir.core](https://github.com/hapifhir/org.hl7.fhir.core)
- Java runtime: [Eclipse Temurin](https://adoptium.net/support/)
- Blaze terminology server: [samply/blaze](https://github.com/samply/blaze)

## Supported Versions

Fixes go into the next release. Only the latest release is supported; update to it before
reporting a problem in an older image.

## Checking Whether Your Image Is Affected

Every release from this point on publishes a Software Bill of Materials (SBOM, SPDX JSON) for
each platform, in two places:

- as release assets, e.g. `mii-fhir-validator-<version>-kds2026-linux-amd64.spdx.json`;
- as an attestation on the image in GHCR.

Scan the SBOM for known vulnerabilities, or look up single components:

```bash
trivy sbom mii-fhir-validator-<version>-kds2026-linux-amd64.spdx.json
docker buildx imagetools inspect ghcr.io/medizininformatik-initiative/mii-fhir-validator:<version>-kds2026 \
  --format '{{ json (index .SBOM "linux/amd64").SPDX }}' > sbom.spdx.json
jq -r '.packages[] | select(.name == "openjdk") | .versionInfo' sbom.spdx.json
```

Trivy does not check the Java runtime; compare the `openjdk` version with the advisory yourself.
For images without an SBOM, check the Java runtime directly:
`docker run --rm --entrypoint java <image> -version`.

Known issues and their workarounds are listed in the documentation, e.g. CVE-2026-114938 under
[`JAVA_OPTS`](https://medizininformatik-initiative.github.io/mii-fhir-validator/configuration.html#java-opts).
More details: [Security](https://medizininformatik-initiative.github.io/mii-fhir-validator/security.html).
