# AGENTS.md

## Project Overview

This repository is the single source for two Docker image families built from the same `8x.Dockerfile` per PHP version:

- `coralhl/alpine-nginx-php8:<tag>` — Nginx + PHP-FPM on Alpine (`FLAVOR=nginx`, default)
- `coralhl/alpine-php-fpm:<tag>` — PHP-FPM only, listening on TCP 9000 (`FLAVOR=fpm`)

`coralhl/alpine-php-fpm` on GitHub is archived; its images are published from here. Base images come from the sibling repo `/mnt/nas/volumes/git-repos/alpine-base-docker` (`coralhl/alpine-base`).

## Build, Check, and Test Commands

```bash
# Static check of a Dockerfile without pulling the base image
DOCKER_BUILDKIT=1 docker build --check -f 84.Dockerfile .

# Build both flavors locally against a local test base
docker build --build-arg BASE_IMAGE=local/alpine-base-test:3.24.4 -f 84.Dockerfile -t local/php84-nginx:8.4 .
docker build --build-arg BASE_IMAGE=local/alpine-base-test:3.24.4 --build-arg FLAVOR=fpm -f 84.Dockerfile -t local/php84-fpm:8.4 .

# Smoke test a built image
docker run --rm local/php84-nginx:8.4 sh -c 'php -v | head -1; nginx -v 2>&1 || echo "no nginx"; php -m | grep -i "^imap$"; grep "^listen" /etc/php84/php-fpm.d/www.conf'

# Script syntax
bash -n start.sh check-versions.sh && for f in build-8*.sh; do bash -n "$f"; done

# Workflow YAML parses
python3 -c "import yaml,glob; [yaml.safe_load(open(f)) for f in glob.glob('.github/workflows/*.yml')]"

# Verify published images against versions.json (set SKIP_PULL=1 for locally built images)
./check-versions.sh
```

Before saying a change works, run a real build for at least one flavor and the checks above. A `--check` pass is not proof that package resolution or runtime assertions succeed.

## Version Policy

- Versions are pinned by **floor constraints** (`pkg~version`), not by exact `pkgver-rN`. This keeps upstream `rN` security bumps flowing automatically.
- Every `8x.Dockerfile` asserts at build time that the resolved PHP/nginx version equals the floor; the build must fail when a floor is not met.
- `versions.json` is the manifest of floors per tag, and `.github/workflows/verify-versions.yml` re-checks published images against it daily. When a floor is raised, update all four places consistently: the Dockerfile `ARG`, `versions.json`, CI, and README.
- Alpine branch support differs per PHP branch. As of 2026-11-21: 3.24 serves php83/84/85 with the November fixes; 3.22 is kept only for PHP 8.2, which is documented as known-vulnerable and EOL 2026-12-31. Do not silently move 8.2 to a newer Alpine.
- nginx floors: `1.30.9` for current images, `1.28.3` for the legacy 3.22 line. Backported patches on 3.22/3.23 report the older version to scanners, so floors there are lower than upstream.

## Build Order and Dependencies

1. Build/push `coralhl/alpine-base:<alpine_ver>` first (`alpine-base-docker`). Tags that do not exist on Docker Hub make `docker build --check` fail with "failed to resolve source metadata".
2. Then build the PHP variants.
3. Commit order when pushing: base repo → this repo → archived `alpine-php-fpm` repo.

## Code Style Guidelines

### Dockerfiles
- Keep `ARG BASE_IMAGE` / `ARG PHP_MIN_VER` / `ARG NGINX_MIN_VER` / `ARG FLAVOR` at the top, before `FROM`, and re-declare them after `FROM` so they are usable in `RUN`.
- Flavor differences are handled inside `RUN` with `[ "$FLAVOR" = "nginx" ]` guards, so both flavors share one Dockerfile per version. Do not add separate `8x-fpm.Dockerfile` files.
- Config files are copied to `/tmp/config/` and installed conditionally; nginx-specific files and the nginx supervisor program are copied only for the nginx flavor.
- Guard anything that touches nginx paths (`/etc/nginx`, `/var/log/nginx`) with an existence check, since the fpm flavor has no nginx.
- PHP version is driven by `ARG PHP_VER_NUM` / `ARG PHP_VER`; never hardcode `php83` paths in new code.
- Do not install virtual provides explicitly (`php8X-cli`, `php8X-zlib` are provided by the base/common packages). `php85` has OPcache compiled into the binary, so there is no `php85-opcache` package.
- Build-only dependencies go in a `--virtual .build-*` set that is removed with `apk del` in the same `RUN`.
- Comments state intent (security floor, why a package is unavailable, known vulnerability); keep them in English.

### Bash scripts
- Use `#!/bin/bash` for `start.sh` (it runs in the image), `#!/bin/bash` plus `set -euo pipefail` for helper scripts.
- `start.sh` is runtime configuration: any edit must be safe when nginx is absent, and must not assume a specific PHP version path.
- Use `sed -i` with `|` delimiters for config substitution, as in the existing blocks.
- Iterate version files with explicit globs (`for f in build-8*.sh`), not hardcoded lists.

### GitHub Actions
- `actions/checkout@v4`. Third-party actions without release tags are pinned to a commit SHA with a comment saying why.
- Each version has its own workflow with `IMAGE_NAME` (nginx) and `FPM_IMAGE_NAME` (fpm); the fpm build step passes `build_args: FLAVOR=fpm`. Keep step `id` values unique within a workflow.
- Keep the daily verification job separate from build workflows.

### Naming
- Image tags: PHP minor version (`8.2` … `8.5`) plus `latest` for the current default, and the full-version tag taken from `versions.json` (`8.4.28`). Both families publish the same set.
- The full tag is derived in CI from `versions.json` (`Resolve full version tag` step), so it must not be hardcoded in a workflow. It is truthful only because the build asserts the resolved PHP version equals the manifest — if a new upstream patch is resolved, the build fails and `versions.json` must be updated first, which moves the full tag.
- `check-versions.sh` checks both forms: the minor/latest tag against the floor, the full tag against exact equality.
- Dockerfile names match the tag: `84.Dockerfile` for `8.4`.
- Environment variables: `UPPER_SNAKE_CASE`. Container user remains `abc` (uid 1000).

## Project Structure
```
├── 82.Dockerfile … 85.Dockerfile   # one file per PHP version, both flavors
├── build-8.x.sh                    # local helper scripts (gitignored): build + push both flavors and the full tag
├── check-versions.sh               # verifies published images against versions.json
├── versions.json                   # floors per tag (single source of truth)
├── start.sh                        # runtime configuration, flavor-aware
├── config/                         # supervisord, php.ini, fpm pools, nginx configs
│   ├── fpm-pool.conf               # unix socket (nginx flavor)
│   └── fpm-pool-tcp.conf           # TCP 9000 (fpm flavor)
├── web/                            # placeholder document root
└── .github/workflows/              # build-n-publish-8.x.yml, verify-versions.yml
```

## Key Dependencies
- Docker with BuildKit (`docker build --check`), `jq` for `check-versions.sh`, `python3` + PyYAML for YAML validation.
- Runtime: `supervisor`, `dcron`, `bash`, `c-client` (for the PECL imap module), `libcap`.
- Base image `coralhl/alpine-base` with mimalloc (`LD_PRELOAD=/lib/libmimalloc.so`).

## Notes
- PHP 8.4 `imap` is not an Alpine package; it is built from PECL `imap-1.0.3` at image build time and enabled by `/etc/${PHP_VER}/conf.d/zz-imap.ini`. Keep the runtime `c-client` package — `imap.so` needs `libc-client.so.1`, which is provided by `c-client`, not by `imap`.
- `gh` is not available here; GitHub-side actions such as archiving a repository must be done in the repo settings.
- Commits and pushes are reported before doing them, and pushed in the order given above.
