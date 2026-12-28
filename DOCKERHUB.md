# lotuswebagency/php

**PHP 7.0 to 8.6, compiled from source, PGO-trained on real applications, hardened, with the
extensions you need already inside.**

Stock PHP images are built with generic flags, carry a full Debian or Alpine userland, and leave
every project to compile its own extensions. This image is built for production PHP: the
interpreter is optimized on real PrestaShop, WordPress, Laravel, Symfony and Drupal traffic, 72
extensions are ready to use, and the image runs non-root on a minimal, signed Wolfi base.

- **Faster PHP.** Profile-guided optimization (PGO) trained on five real application stacks, plus
  ThinLTO on 8.5: about 13% faster than the official `php:8.5` image on CPU-bound code and 2 to 4%
  more requests per second on Laravel ([benchmarks](https://github.com/LotusWebAgency/docker-images-php#benchmarks)).
- **Batteries included.** 53 extensions compiled in (redis, imagick, igbinary, apcu, memcached,
  zstd and the core set). 19 more load with one variable: xdebug, mongodb, swoole, amqp and others.
- **Configured by environment.** Memory, opcache, JIT, uploads and the FPM pool are `PHP_*`
  variables. The FPM pool and opcache size themselves from the container's memory limit.
- **Secure by default.** Non-root (`www-data`), PIE, full RELRO, `_FORTIFY_SOURCE=3`, CET or
  PAC/BTI, no setuid bits, read-only root filesystem support and optional Snuffleupagus rulesets
  for WordPress, PrestaShop and Laravel.
- **Verifiable.** Every image passes a Trivy gate (no fixable HIGH or CRITICAL findings in the
  packages Trivy sees, which leaves out PHP itself, PECL extensions and vendored libraries), is
  signed with Cosign and carries an SBOM and SLSA provenance.
- **Every version, both architectures.** 12 PHP versions, 6 flavors, `linux/amd64` and
  `linux/arm64`, rebuilt weekly.

[GitHub](https://github.com/LotusWebAgency/docker-images-php) ·
[Full documentation](https://github.com/LotusWebAgency/docker-images-php#readme) ·
[Lotus Web Agency](https://lotuswebagency.com/)

## Quick start

```yaml
services:
  php:
    image: lotuswebagency/php:8.5-fpm
    volumes:
      - ./:/app
    environment:
      PHP_MEMORY_LIMIT: 512M
      PHP_TIMEZONE: UTC
      PHP_EXT_ENABLE: xdebug
```

Point your web server's FastCGI at `php:9000`. To build an application image:

```dockerfile
FROM lotuswebagency/php:8.5-cli-builder AS build
COPY composer.json composer.lock ./
RUN composer install --no-dev --optimize-autoloader
COPY . .

FROM lotuswebagency/php:8.5-fpm
COPY --from=build --chown=root:root /app /app
```

## Tags

Tags follow `{version}-{flavor}`, for example `8.5-fpm` or `8.4-cli`. Versions: `7.0` to `8.6`.
`latest` and `8.5` are `8.5-fpm`. `8.5.14-fpm` names the exact patch release.

| Flavor | Use |
|---|---|
| `fpm` | PHP-FPM on port 9000, with a FastCGI healthcheck. |
| `cli` | Scripts, cron jobs, queue workers. |
| `fpm-slim`, `cli-slim` | The same PHP, about 45 MB smaller: no `apk`, curl or database clients. |
| `cli-builder` | Build stages: Composer, Node.js 26, npm, git. |
| `ext-builder` | Build stages that compile extra PHP extensions (`phpize`, gcc). |

PHP 8.4 and later also ship `-v3` tags (`8.5-fpm-v3`) built for newer CPUs: x86-64-v3 or Neoverse
N2/V2 class arm64. On Apple silicon, Graviton2 or Graviton3, use the default tags.

**PHP 8.1 and older are end-of-life upstream.** They carry backports for some CVEs, including
CVE-2026-109618 and CVE-2026-109619, and are still exposed to others. Those backports change
behavior: exceeding `memory_limit` ends the worker at once, as does `max_execution_time` on 7.0. See
[what is patched and what is open](https://github.com/LotusWebAgency/docker-images-php/blob/main/README.md#older-php-versions)
and the [support policy](https://github.com/LotusWebAgency/docker-images-php/blob/main/SUPPORT.md).

On 8.6, `xdebug` is 3.6.0alpha1 and `swoole` is not available yet.

Tags move with patch releases and weekly rebuilds. Pin `@sha256:...` in production.

## Environment variables

| Variable | Default | Sets |
|---|---|---|
| `PHP_MEMORY_LIMIT` | fpm `256M`, cli `512M` | `memory_limit` |
| `PHP_MAX_EXECUTION_TIME` | fpm `300`, cli `0` | `max_execution_time` |
| `PHP_UPLOAD_MAX_FILESIZE`, `PHP_POST_MAX_SIZE` | `128M` | Upload limits |
| `PHP_TIMEZONE` | unset | `date.timezone` |
| `PHP_DISPLAY_ERRORS` | `Off` | Errors always go to stderr |
| `PHP_SESSION_COOKIE_SECURE` | `1` | Set `off` for a site served over plain HTTP |
| `PHP_DISABLE_FUNCTIONS` | fpm: `exec`, `system`, `shell_exec` and similar | Adds to the built-in list |
| `PHP_OPCACHE_VALIDATE_TIMESTAMPS` | `1` | Set `0` when code is baked into the image |
| `PHP_OPCACHE_MEMORY` | from the memory limit | `opcache.memory_consumption` |
| `PHP_OPCACHE_JIT` | `tracing` | `opcache.jit` (8.1+) |
| `PHP_OPCACHE_PRELOAD` | unset | `opcache.preload` |
| `PHP_EXT_ENABLE` | unset | Shared extensions to load, e.g. `ldap,uuid` |
| `PHP_SNUFFLEUPAGUS` | unset | `default`, `wordpress`, `prestashop` or `laravel` |
| `PHP_FPM_MAX_CHILDREN` | from the memory limit | FPM pool size; `PHP_FPM_WORKER_MEMORY` (64 MB) tunes it |
| `PHP_FPM_PM`, `PHP_FPM_MAX_REQUESTS` | `dynamic`, `1000` | FPM process manager |
| `PHP_FPM_PROCESS_CONTROL_TIMEOUT` | `8s` | How long `docker stop` and reloads let requests finish |
| `PHP_FPM_STATUS_PATH` | `/fpm-status` | `off` disables it; [block it behind a web server](https://github.com/LotusWebAgency/docker-images-php#status-page) |

Drop-in ini files go in `/usr/local/etc/php/conf.d/` and must sort after `10-php.ini`. The full list,
the autotuning rules and the Kubernetes setup are in the
[configuration reference](https://github.com/LotusWebAgency/docker-images-php#configuration).

## Image facts

- Entrypoint `tini` (do not add `--init`), working directory `/app`, user `www-data` (UID 33).
- Logs go to stderr. The only path the image writes is `/tmp`.
- Package manager is `apk`. There is no `apt`, `pecl` or `docker-php-ext-install`: compile extra
  extensions in an `ext-builder` stage
  ([example](https://github.com/LotusWebAgency/docker-images-php#adding-your-own-extension)).
- `mysql`, `mysqldump` and `psql` clients are in every non-slim image.

## Hardened deployment

```yaml
services:
  php:
    image: lotuswebagency/php:8.5-fpm
    read_only: true
    tmpfs: ["/tmp:rw,noexec,nosuid,nodev,size=256m"]
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]
    mem_limit: 1g
    environment:
      PHP_SNUFFLEUPAGUS: laravel
      PHP_OPCACHE_VALIDATE_TIMESTAMPS: "0"
```

Details and the Kubernetes `securityContext`:
[Hardened deployment](https://github.com/LotusWebAgency/docker-images-php#hardened-deployment).

## Benchmarks

Measured in December 2026 on an idle Xeon E-2286G (6 cores) against the official `php:8.5.13`
image, with identical effective settings on both sides (checked by diffing the ini values before
any timing).

**CPU-bound workload** (`tests/bench/workload.php`, held out of the PGO training; one pinned core,
15 interleaved runs, median time, lower is better):

| Mode | `lotuswebagency/php:8.5-cli` | `php:8.5.13-cli` | Difference |
|---|---|---|---|
| opcache off | 0.301 s | 0.345 s | 12.8% faster |
| opcache on, JIT off | 0.299 s | 0.347 s | 13.8% faster |
| JIT tracing | 0.290 s | 0.334 s | 13.1% faster |

**Real applications** behind nginx and PHP-FPM (6 static workers, the official image extended with
the same extensions the apps need, same ini, wrk, 4 interleaved runs per side, JIT off and on):

| Application | Requests per second, ours vs official |
|---|---|
| Laravel | +2.2 to +4.3%, ahead in every run |
| WordPress | -1.4 to +3.4%, ahead on most pages |
| PrestaShop | 0 to +0.8%, level (database-bound) |

The interpreter itself is about 13% faster. In a full application the gain shrinks to what PHP
execution is of the request time, and database or I/O-bound pages see little difference.

## Verify the image

```sh
cosign verify lotuswebagency/php:8.5-fpm \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity 'https://github.com/LotusWebAgency/docker-images-php/.github/workflows/ci.yml@refs/heads/main'
```

Images built before 2026-12-21 were signed under the previous repository name. Verify them with `--certificate-identity 'https://github.com/LotusWebAgency/php/.github/workflows/ci.yml@refs/heads/main'`.

## Migrating

- From `dementev/php-fpm-with-ext`: every tag has a same-named successor
  ([notes](https://github.com/LotusWebAgency/docker-images-php#migrating-from-php-fpm-with-ext)).
- From a Debian or Alpine PHP image:
  [package and path differences](https://github.com/LotusWebAgency/docker-images-php#moving-from-a-debian-or-alpine-base).

## Related images

The Lotus Web Agency image family on Docker Hub:

| Image | What it does |
|---|---|
| [`lotuswebagency/php`](https://hub.docker.com/r/lotuswebagency/php) — [source](https://github.com/LotusWebAgency/docker-images-php) | PHP 7.0 to 8.5 compiled from source on Wolfi, hardened and signed |
| [`lotuswebagency/mysql-percona`](https://hub.docker.com/r/lotuswebagency/mysql-percona) — [source](https://github.com/LotusWebAgency/docker-images-mysql-percona) | Percona Server for MySQL 8.4 and 9.7 LTS with XtraBackup, compiled from source with PGO and hardened |
| [`lotuswebagency/nginx-nodejs`](https://hub.docker.com/r/lotuswebagency/nginx-nodejs) — [source](https://github.com/LotusWebAgency/docker-images-nginx-nodejs) | Rootless Node.js runtime behind Nginx, with sanitized logs and optional Loki delivery |
| [`lotuswebagency/angie`](https://hub.docker.com/r/lotuswebagency/angie) — [source](https://github.com/LotusWebAgency/docker-images-angie) | Public-facing reverse proxy and TLS terminator: Angie, the nginx fork, with brotli, zstd and cache-purge |
| [`lotuswebagency/nginx`](https://hub.docker.com/r/lotuswebagency/nginx) — [source](https://github.com/LotusWebAgency/docker-images-nginx) | nginx mainline for static sites and SPAs behind that proxy |
| [`lotuswebagency/adminer`](https://hub.docker.com/r/lotuswebagency/adminer) — [source](https://github.com/LotusWebAgency/docker-images-adminer) | Adminer 6 with ten database drivers and native dumps and restores, for reaching the databases above |
| [`lotuswebagency/deploy`](https://hub.docker.com/r/lotuswebagency/deploy) — [source](https://github.com/LotusWebAgency/docker-images-deploy) | Docker CLI, buildx, compose, ssh, rsync and friends for CI and deploy jobs, with an sshd sidecar mode |
| [`lotuswebagency/postgres`](https://hub.docker.com/r/lotuswebagency/postgres) — [source](https://github.com/LotusWebAgency/docker-images-postgres) | Percona Server for PostgreSQL 19 compiled from source on Wolfi, with pgvector, pg_cron and pg_tde, a drop-in for the official image |

Built by [Lotus Web Agency](https://lotuswebagency.com) and [Vasilii Dementev](https://vasiliidementev.com).

## About

Built and maintained by [Vasilii Dementev](https://vasiliidementev.com) at
[Lotus Web Agency](https://lotuswebagency.com/). All our open-source
work: [lotuswebagency.com/open-source](https://lotuswebagency.com/open-source/).

Issues and pull requests: [GitHub](https://github.com/LotusWebAgency/docker-images-php). Security reports:
[SECURITY.md](https://github.com/LotusWebAgency/docker-images-php/blob/main/SECURITY.md). Packaging is MIT
licensed; PHP and the bundled extensions keep their own licenses.
