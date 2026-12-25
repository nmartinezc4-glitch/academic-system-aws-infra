# Academic System: AWS Infrastructure, Containers and CI

[Español](README.es.md)

Infrastructure as code (OpenTofu), container definitions, monitoring
configuration and deployment scripts for running a Symfony/PostgreSQL
academic system on AWS (`us-east-1`), plus a GitHub Actions workflow that
checks this repository for mistakes and leaked secrets.

> **Scope and attribution.** This repository contains only the infrastructure
> work that I wrote for a university team project: Docker and Compose
> configuration, database and web-server hardening, monitoring, infrastructure
> as code for AWS (OpenTofu), deployment scripts and a CI workflow with
> security checks. The application itself is a team project: its source code,
> SQL schema and data belong to the team and are **not** included. Secrets,
> environment files and OpenTofu state are not included either. I did not
> write the application source code; in my copy of the project, the only
> application-level changes I made were security updates to the PHP
> dependencies. The MIT License applies only to the files in this repository.

## What is included

Status legend:
- **Standalone:** does not need the application source code to be read or used for its own purpose. Not every such file is checked by CI.
- **Requires app:** needs the application code, or the images and stack built from it, to build or run.
- **Reference:** tied to the original project layout; not run end to end since its latest changes.

Deployments were run from the original project, not from this repository.

| Path | Status | Purpose |
| --- | --- | --- |
| `.github/workflows/ci.yml` | Standalone | Public CI workflow (`pull_request` and `push` to `main`, read-only permissions, actions pinned by commit SHA and tool binaries verified by SHA-256; see the file for exact versions and hashes) with three parallel jobs: `checks` (forbidden files check, `bash -n` shell syntax, Trivy misconfiguration and secret scans), `tofu` (format check and `validate` for `infra/tofu-base` and `infra/tofu`), and `gitleaks` (working tree and full history scan). Does not build images or deploy. |
| `infra/tofu-base/` | Standalone | OpenTofu root for AWS cost budgets (one of them ignores credits), with encrypted local state. `imports.tf` adopts budgets that already existed, so review it before using another account. |
| `infra/tofu/` | Standalone | OpenTofu root for the disposable AWS environment: ECR repositories, instance IAM role, security group with no inbound rules, EC2 instance and private S3 bucket. Encrypted local state. |
| `infra/ecr/lifecycle-policy.json` | Standalone | ECR lifecycle policy read by `infra/tofu/ecr.tf`. |
| `monitoring/prometheus/prometheus.yml` | Standalone | Prometheus scrape configuration. |
| `monitoring/grafana/grafana.ini` | Standalone | Turns off the `sqlExpressions` feature toggle to mitigate `CVE-2026-142621`, because the pinned image is still an affected release. Mounted read-only by `compose.yaml`. |
| `monitoring/grafana/provisioning/` | Standalone | Grafana datasource and dashboard provisioning (`datasources/prometheus.yml`, `dashboards/dashboards.yml`). |
| `monitoring/grafana/dashboards/sistema-academico.json` | Standalone | Grafana dashboard definition. |
| `docs/grafana-dashboard.png` | Standalone | Screenshot of the Grafana dashboard. |
| `docker/app.env.example`, `docker/postgres.env.example` | Standalone | Example environment variable templates without real secrets. |
| `.gitignore`, `LICENSE` | Standalone | Repository ignore rules and MIT License covering only the files in this repository. |
| `Dockerfile`, `.dockerignore` | Requires app | Application container image definition (`app` and `web` stages) and build-context exclusions. Base images, the `composer` image used in `COPY --from`, and the Dockerfile `syntax` directive are referenced by tag, not by digest. |
| `compose.yaml` | Requires app | Local Compose stack and optional monitoring profile. Monitoring images are pinned by tag and digest; the local PostgreSQL image uses a major-version tag only. |
| `deploy/compose.prod.yaml` | Requires app | Production Compose definition for running the application stack (pins PostgreSQL by digest and expects app/web image digests via environment variables). |
| `deploy/bootstrap.sh` | Requires app | Host bootstrap script for the production deployment environment. |
| `docker/app-entrypoint.sh` | Requires app | Application container entrypoint script. |
| `docker/nginx/default.conf` | Requires app | Nginx server configuration for the application stack. |
| `docker/db/init/` | Requires app | Local PostgreSQL initialization scripts (`01-roles.sh`, `02-monitor-role.sql`). |
| `docker/db/init-prod/01-roles.sh` | Requires app | Production PostgreSQL role initialization script. |
| `scripts/backup.sh` | Requires app | Backup script for the running stack. |
| `scripts/publish-images.sh` | Requires app | Builds and publishes container images for AWS deployment. |
| `deploy/load-schema.sh` | Reference | Schema loading script kept as reference for the original project layout (expects a local schema directory and load-order file). |
| `deploy/schema-order.example.txt` | Reference | Example schema load-order template (real filenames and table names are excluded). |
| `scripts/send-bundle.sh` | Reference | Bundle transfer script kept as reference for the original project layout. |

### Not included

The following categories are intentionally excluded from this repository:
- Application source code and dependency manifests.
- SQL schema definitions and seed data.
- Team documentation and project reports.
- Secrets, populated environment files and OpenTofu state files.
- Local verification evidence containing account identifiers or private metadata.

## Architecture

### Local stack (`compose.yaml`)

```text
Browser ─▶ 127.0.0.1 ─▶ web (Nginx) ─▶ app (PHP-FPM) ─▶ db (PostgreSQL)

monitoring profile:
  Grafana ─▶ Prometheus ─▶ nginx-exporter ─▶ web
                        └▶ postgres-exporter ─▶ db
```

*(A screenshot of the local Grafana dashboard is included in `docs/grafana-dashboard.png`.)*

### AWS environment (`infra/tofu` and `infra/tofu-base`)

`infra/tofu` is disposable; `infra/tofu-base` is persistent.

```text
AWS (us-east-1)
  ├── Persistent cost controls (`infra/tofu-base`): AWS Budgets (notification-only, including a credit-excluded monthly budget)
  └── Disposable environment (`infra/tofu`):
        ├── Private ECR repositories (`ecr.tf`) + lifecycle policy (`infra/ecr/lifecycle-policy.json`)
        ├── Private S3 bucket (`s3.tf`)
        └── EC2 instance (`instance.tf`)
              ├── Instance IAM role (`iam.tf`)
              ├── Security group with no inbound rules; outbound TCP 80 and 443 allowed (`network.tf`; 443 is also required by Session Manager)
              └── Production stack (`deploy/compose.prod.yaml`) accessed only via AWS Systems Manager Session Manager port forwarding
```

## Decisions and evidence

The following were checked on the original deployment, not from this repository:

- **No inbound access:** the security group has no inbound rules.
- **Instance metadata:** IMDSv2 is required; a container could not obtain a token.
- **Least-privilege database role:** the application role cannot create tables or run `COPY ... PROGRAM`.
- **File-based secrets:** app and database secrets did not appear in `docker inspect`.
- **Immutable image tags:** re-pushing an existing tag with different content was rejected.

Repository, monitoring and state decisions:

- **Separate public repository built from an allowlist:** exported with `git archive` from the private copy so application source code, SQL schemas, team documentation, secrets and state files are excluded by default, then checked with secret and pattern scans before publication.
- **Patch-based synchronization:** infrastructure updates from the private copy are applied via `git diff` patches (excluding repository-specific files) rather than copying whole directories, preserving public-only differences.
- **No repeated tool or image versions in prose:** pinned tags, digests and exact tool versions live in `compose.yaml`, `deploy/compose.prod.yaml`, `Dockerfile`, `.github/workflows/ci.yml` and `infra/*/versions.tf` to avoid documentation drift.
- **Encrypted local OpenTofu state:** configured in `infra/tofu/encryption.tf` and `infra/tofu-base/encryption.tf` using a passphrase supplied only via `TF_VAR_state_passphrase` (never committed or stored in `.tfvars`).
- **Grafana toggle mitigation verified by observable behavior:** Setting `GF_FEATURE_TOGGLES_SQLEXPRESSIONS` did not turn the toggle off in testing; a read-only `grafana.ini` did. In `featureToggles` from `/api/frontend/settings`, the key was `true` before and absent after (2026-12-23).
- **Three AWS Budgets:** two net-spend budgets (which include AWS credits) plus a credit-excluded monthly budget (`3 USD`, alerts at 80% and 100%, notification-only) to monitor gross usage before credits run out.

## Continuous integration

The public workflow (`.github/workflows/ci.yml`) runs on `pull_request` and `push` to `main` with `permissions: contents: read`. Actions are pinned by full commit SHA and tool binaries are verified by SHA-256 (cryptographic signature verification is not performed in CI).

| Verified behavior | Where demonstrated |
| --- | --- |
| Tracking a forbidden file fails CI | PR #1 |
| A shell syntax error fails CI (`bash -n`) | PR #1 |
| Trivy flags port 22 open to the internet (`AWS-0107`, `HIGH`) | PR #1 |
| A tampered Trivy SHA-256 checksum fails installation | PR #1 |
| Full-SHA action policy blocks a tag-referenced action during job setup | PR #1 |
| `tofu fmt` fails on unformatted OpenTofu files | PR #2 |
| `tofu validate` fails on an unknown reference and on a missing file | PR #2 |
| A tampered provider lockfile fails `tofu init` | PR #2 |
| `gitleaks` detects a generic secret in the working tree and, after deletion, in Git history | PR #3 |
| A tampered `gitleaks` SHA-256 checksum fails installation | PR #3 |

**What CI does not cover:** Trivy (version pinned in `ci.yml`) does not scan `compose.yaml` or `deploy/compose.prod.yaml` (tested); CI does not build or push images, does not deploy to AWS, and only syntax-checks shell scripts; it does not execute the deployment scripts.

## Accepted risks

*(Vulnerability counts below were measured on 2026-12-25 with Trivy `0.76.2`, vulnerability DB v2 `2026-12-25 19:14:42 UTC`. Monitoring images were scanned with `trivy image --scanners vuln --severity HIGH,CRITICAL` without `--ignore-unfixed`; the production PostgreSQL image was scanned with `--ignore-unfixed` as noted in its row. Review dates are self-imposed maintenance checkpoints.)*

| Risk | Details and current controls | Review date |
| --- | --- | --- |
| Unpinned external images and Dockerfile syntax | `Dockerfile` references its base images, the `composer` image used in `COPY --from`, and the `# syntax=` directive by tag; `compose.yaml` references the local PostgreSQL image by major-version tag only. Building with `--pull` can pull an image less than 14 days old, and Trivy does not check image age. | 2026-12-30 |
| Pinned production PostgreSQL image with fixable vulnerabilities | The image pinned in `deploy/compose.prod.yaml` reports `1 CRITICAL` and `43 HIGH` (`44` findings, `35` unique CVEs) with fixes available (scanned 2026-12-25 with `trivy image --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed`). The `CRITICAL` one (`CVE-2025-68121`, `crypto/tls`) is in the Go standard library built into `gosu`, which the entrypoint uses only to drop from `root` to `postgres`. It is assessed as not reachable because `gosu` makes no TLS connections; this has not been verified with `govulncheck`. The `HIGH` findings have not been assessed individually here. The database port is not published. | 2026-12-30 |
| Held Docker and `containerd` packages | Docker and `containerd` packages are held on the host, so they do not receive automatic security patches until manually reviewed and upgraded. | 2026-12-30 |
| Native ECR scanning coverage | Native ECR image scanning returns `None`; the actual vulnerability check is Trivy before pushing images. | 2026-12-30 |
| Pinned CI tool versions | Review pinned Trivy, OpenTofu and `gitleaks` versions in `.github/workflows/ci.yml` (tracked in public issue #4). | 2026-12-30 |
| Monitoring stack and Grafana `CVE-2026-142621` | All four monitoring images pinned in `compose.yaml` report `0 CRITICAL` (scanned 2026-12-25 with `trivy image --scanners vuln --severity HIGH,CRITICAL`). Grafana reports `0 CRITICAL` and `107 HIGH` (`14` unique CVEs; `7` in `bin/grafana`, `100` in bundled plugins) and is affected by `CVE-2026-142621` (fixed in `13.3.4`, released 2026-12-22; waiting 14 days); mitigated with `sqlExpressions = false` in `monitoring/grafana/grafana.ini` (mounted read-only), bound to `127.0.0.1` only, no anonymous access, no `Viewer` users, not deployed to AWS. Prometheus reports `0 CRITICAL` and `12 HIGH` (`5` unique CVEs; `6` per Go binary `prometheus`/`promtool`, `0` in OS packages). Nginx exporter reports `0 CRITICAL` and `6 HIGH` (`5` unique CVEs). Postgres exporter reports `0 CRITICAL` and `6 HIGH` (`5` unique CVEs). | 2027-01-05 |
| ECR credential helper package lag | `amazon-ecr-credential-helper` is installed from Ubuntu `universe` (verified by `apt`), but Ubuntu's packaged version lags behind the upstream release. | 2027-01-15 |
| S3 bucket encryption check (`AVD-AWS-0132`) | The bucket uses SSE-S3 instead of a customer-managed KMS key. Ignored via `#trivy:ignore:AVD-AWS-0132:exp:2027-06-06` in `infra/tofu/s3.tf` (conservative review date, not an AWS expiration; CI will intentionally fail on that date). | 2027-06-06 |
| Outbound HTTP/HTTPS (`AVD-AWS-0104`) | Security group allows outbound TCP 80 and 443 (`#trivy:ignore:AVD-AWS-0104` in `infra/tofu/network.tf`) for package/image pulls and Session Manager (443). | Permanent |
| No TLS termination on AWS | Instance has no public inbound rules and is accessed only over Session Manager port forwarding. | No date |
| Tool integrity by SHA-256 only | CI verifies downloaded binaries by SHA-256 without cryptographic signature verification. | No date |
| Limited static analysis coverage | Trivy does not scan Compose files; ShellCheck is not yet pinned in CI. | No date |

## Limitations and differences from the original project

- **Not runnable on its own for the full app:** building and running the application requires the team's Symfony source code and SQL schema, which are not part of this repository.
- **Deployment scripts kept as reference:** `deploy/load-schema.sh` and `scripts/send-bundle.sh` were adjusted to remove project-specific paths and names, and have not been executed end to end since their latest edits.
- **Public-only differences:** this repository uses its own `.gitignore`, `.github/workflows/ci.yml` and `LICENSE`; `Dockerfile` points source labels to this repository; `deploy/load-schema.sh` defaults `SCHEMA_DIR` to `../schema`; `deploy/schema-order.example.txt` replaces the private load-order file; `scripts/send-bundle.sh` includes a reference header and a generalized path; `infra/tofu-base/terraform.tfvars.example` is provided as a template; and `variables.tf` descriptions are in English.
- **Last synchronized point:** synchronized from the private source copy up to commit `780a790`.

## How to use

### Prerequisites

- OpenTofu matching the exact version constraint in `infra/tofu/versions.tf` and `infra/tofu-base/versions.tf`.
- Docker and Docker Compose (for validating or adapting the local stack when combined with a compatible Symfony/PostgreSQL application).
- AWS CLI credentials with permissions for `us-east-1` — required **only** for `tofu plan` or `tofu apply`, not for local validation (`-backend=false` and `validate`).

### OpenTofu configuration and state encryption

1. Copy `infra/tofu-base/terraform.tfvars.example` to `infra/tofu-base/terraform.tfvars` (ignored by Git) and fill in your own values. Review `infra/tofu-base/imports.tf` before running against a new AWS account, as it adopts pre-existing budgets.
2. Supply the state encryption passphrase (minimum 16 characters) interactively so it does not remain in shell history or `.tfvars`:

```bash
read -rsp "State passphrase: " TF_VAR_state_passphrase; echo
export TF_VAR_state_passphrase
```

3. Run local validation without AWS credentials or modifying AWS resources:

```bash
tofu -chdir=infra/tofu-base init -lockfile=readonly -backend=false
tofu -chdir=infra/tofu-base validate
tofu -chdir=infra/tofu init -lockfile=readonly -backend=false
tofu -chdir=infra/tofu validate
```

> **Local state warning:** both OpenTofu roots use `backend "local" {}` with client-side encryption. The encrypted local state file is a single point of failure—if lost, OpenTofu loses track of managed resources. Keep an encrypted backup outside the working directory (for example under `~/tofu-state` and an external private backup).

### Cost notes (estimates) and destroying resources

- Running two full create-and-destroy validation cycles of the disposable AWS environment cost approximately **1.07 USD gross** (~0.50 USD per cycle, estimate before AWS credits, observed in December 2026).
- Notification-only AWS Budgets incur no additional cost; they send alerts but do not stop spending.
- **Destroying resources:** `tofu destroy` applies **only** to `infra/tofu`, not to `infra/tofu-base` (which is persistent). Review the plan carefully before confirming: `destroy` is irreversible and deletes the instance, its data and all managed resources in that root. Back up anything you want to keep beforehand.

## License

Released under the [MIT License](LICENSE). The license applies only to the infrastructure files in this repository and does not imply endorsement by any university or cover the excluded team application code.
