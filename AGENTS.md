# AGENTS.md — working in this repo

Read this before changing anything. This is a bare database template,
not an app. Keep it minimal, pinned, and honest.

## The gap this template is for

PostgreSQL 19 GA lands **19 Nov 2026** (RC2 12 Nov). As of 2026-11-11
there is **no dedicated PG19 template on the Railway marketplace**,
and Railway's own PostgreSQL template still pins postgres-ssl:18.
PostgreSQL 14 hits end of life on 12 Nov 2026, the same week, which
forces an upgrade wave. The edge is the timing window: be the first
well made standalone PG19 template on GA day, before the official
template bumps to 19 and before other community authors publish
theirs. The window is real but its length is unknown, so speed on
GA day matters, and quality is what converts the visitors who arrive
by exact version search.

This is a gap play, not a head on fight with the official template.
The official template has 391K projects and offers HA, backups and
security patches. This template wins only while it is the only
standalone PG19 on the marketplace.

Naming (2026-11-30, Ahmed's call, same strategy as the n8n
template): the marketplace title is exactly "PostgreSQL", the
bare term that gates postgres searches (verified live: exactly
"PostgreSQL" is #1 for a "postgres" search and #1-#4 for
"postgresql"; no top-16 result is titled exactly "Postgres",
so "Postgres" was tried and corrected the same day). The
template ranks #1 for "postgresql" (was #15 as "PostgreSQL19",
and #70 for "postgres"). The slug stays
postgresql-19-pgvector. The PG19 + pgvector detail lives in
the description ("PostgreSQL 19 with pgvector and TLS") and
the overview body, not the title.

## Stack (pinned — do not bump majors casually)

- PostgreSQL **19.0** + **pgvector 1.0.0**. Base is the official
  Docker Hub image, `postgres:19.0`, pinned by tag and amd64
  digest (sha256:3fb624f672a1cb628d0bdc0f533cffad31345421eedf16ab1f85ed1ea0d07d2e),
  plus pgvector 1.0.0 built from source, pinned by commit
  (5ffa949c3f286ec8fe3b37ec4c17dd24d2522afc). pgvector 1.0.0
  shipped 2026-12-08 (renumbered from the expected 0.9.0);
  PGDG had not packaged it yet, so the Dockerfile builds it
  the way the pgvector project's own image does. Earlier
  builds took pgvector 0.8.7 from PGDG
  (`postgresql-19-pgvector=0.8.7-2.pgdg13+1`, verified
  2026-11-27). The TLS wrapper sets
  `ssl_groups='X25519MLKEM768:X25519:prime256v1:secp384r1'`
  so TLS 1.3 offers post-quantum hybrid key exchange; the
  image build fails if the server rejects the group list.
  Ahmed's call 2026-11-27, reversing the 2026-11-23 switch to
  the pgvector project's image: he prefers the official base
  image. The PostgreSQL and pgvector packages underneath are
  the same PGDG builds either way.
- Prebuilt image: this Dockerfile is the build source for
  `ghcr.io/ninja-templates/postgres-19-pgvector:19.0`, built by
  GitHub Actions; the Railway template references that image,
  not a repo build. First build 2026-11-27, image digest
  `sha256:20493d4e7a1d6074c36cf129060c6b0e48be5d7a69d4c57748124c1207217d7b`,
  pinned in the Composer the same day.
  Bump rule: when a pgvector or PostgreSQL patch lands, bump
  the pin in the Dockerfile, rebuild the image, retest live,
  then update the template's image digest. The 2026-12-08
  bump took pgvector 0.8.7 (PGDG) to 1.0.0 (source build,
  commit 5ffa949c3f286ec8fe3b37ec4c17dd24d2522afc, because
  PGDG had not packaged 1.0.0 yet) and added the
  X25519MLKEM768 hybrid group to the TLS wrapper; new image
  digest sha256:6a4aecbad0834ef33510bffa72f6b17cf0d0da610285393942ab62e3b50e463d
  (Actions run 48064273870, commit 118ed78). Existing
  databases need ALTER EXTENSION vector UPDATE after
  redeploying to move the installed extension to 1.0.0.
- The 1.0.0 image was LIVE VERIFIED 2026-12-08: fresh deploy
  from the published page (project test-pg19-template-20261208)
  confirmed PostgreSQL 19.0, pgvector 1.0.0 pre-created,
  ssl_groups led by X25519MLKEM768 (an MLKEM-only TLS 1.3
  handshake passed on the identical image in project
  test-pg19-100-20261208; it had failed before the ssl_groups
  fix the same day), kNN order 1, 3, 2, wrong password
  rejected, and rows plus extension persisted across restart
  with the certificate reused from the volume. The template
  was switched to the image in the Composer the same day.
  Earlier bases were live verified 2026-11-20, 2026-11-23 and
  2026-11-27 (pgvector 0.8.7).
- History: the template first shipped on 2026-11-20 with its own
  `debian:trixie-slim` + PGDG image, because the official image
  did not exist when PG19 went GA on 19 Nov 2026 (Ahmed's
  standing instruction: build our own, never wait for official
  images while a version is released). The Docker Hub tags
  landed on 2026-11-20 and Ahmed approved moving to the official
  image the same day, judging it better on trust and patch
  cadence; the PostgreSQL and pgvector packages underneath are
  the same PGDG builds either way. The custom entrypoint was
  retired with the switch; the official entrypoint runs the
  init SQL in `/docker-entrypoint-initdb.d`. On 2026-11-23 the
  base moved again, to the pgvector project's image (same
  entrypoint lineage, so the init and volume contracts are
  unchanged); see the Stack bullet above for the rationale.
  On 2026-11-27 the base moved back to the official image
  plus pgvector from PGDG (Ahmed's call, reversing
  2026-11-23: he prefers the official base image; same
  entrypoint lineage, so the init and volume contracts are
  unchanged).
- No app code, no driver, no framework lives here. The code is
  the init files in `initdb.d/`, the TLS entrypoint wrapper, the
  backup service in `services/backup/`, and the local parity
  test in `scripts/`.
- Feature build (2026-11-20, Ahmed's call): TLS on by default
  via `docker-entrypoint-wrapper.sh` (self-signed certificate on
  the volume, `PG_SSL=off` disables); first-boot dump import
  via `initdb.d/20-import-dump.sh` (`POSTGRES_INIT_DUMP_URL` /
  `POSTGRES_INIT_DUMP_BASE64`); scheduled pg_dump backups to a
  Railway Bucket via `services/backup/` (daily cron, retention
  count, archive verified readable before upload). Backups are
  scheduled dumps, NEVER point-in-time recovery, and the
  feature may only be claimed after a restore drill passes on a
  live deploy. REMOVED from the template 2026-11-23 (Ahmed's
  call): the backup service and bucket are no longer template
  components; they remain in `services/backup/` as an optional
  add-on a user can deploy alongside. The template is the
  database alone, matching the official template's one service
  shape and removing the deploy flow's cron confirmation stop. Auto upgrade stays out until the PostgreSQL 20
  cycle; the upgrade path is dump and restore.
- Volume: `/var/lib/postgresql`. Since PostgreSQL 18 the
  official image keeps data in a major-version subdirectory
  (`19/docker`) under that mount. NEVER mount the volume at the
  old `/var/lib/postgresql/data` path with the official image:
  its entrypoint detects the stale layout and refuses to start
  (live test failure, 2026-11-20). Our retired custom image set
  PGDATA itself, which is why the old path worked with it.

## The one rule that matters

**Never fake a capability.** A health check that cannot reach the
database is a failure, even if the process is running. A test that
did not run is "not tested", not a pass. A live Railway deploy that
has not happened is "untested", not "proven". Say exactly which of
these is true in the README and in every test report.

**Never ship a release candidate.** Build at GA, not RC. RC2 lands
12 Nov; it is for tooling preparation only.

## Layout

- `README.md` — template description, exact Composer settings,
  variables, connection string, honest scope.
- `railway-template.json` — transcription of the exact Template
  Composer settings for publishing. Railway does NOT read this file
  automatically; it exists so the published template can be reviewed
  and reproduced exactly.
- `docker-compose.yml` — local equivalent of the Composer settings
  (same image, volume path, variable names). Requires Docker; the
  parity test script does not.
- `.env.example` — variable names only, placeholders only. Never put
  a real password here, in tests, or in example files.
- `docker-entrypoint-wrapper.sh` — generates the self-signed
  TLS certificate on first start and starts the server with
  `ssl=on`, then execs the official entrypoint.
- `initdb.d/10-pgvector.sql` — creates the vector extension at
  first start. `initdb.d/20-import-dump.sh` — applies the
  optional user dump at first start (see its header).
- `services/backup/` — the backup cron service: its own
  Dockerfile (same pinned base plus the AWS CLI) and
  `backup.sh` (dump, verify, upload, prune).
- `scripts/local-test.sh` — installs the pinned PGDG packages
  (PostgreSQL 19 + pgvector) if missing, starts a scratch
  cluster on /tmp, sets a runtime generated password, runs the
  round-trip plus a pgvector nearest-neighbour check, checks
  wrong password rejection and restart persistence, stops the
  server, writes JSON evidence to `docs/`.
- `scripts/roundtrip.sh` — psql client round-trip. Reads credentials
  from the environment only; it has no default password.
- `docs/parity-test-plan.md` — the GA day checklist, in order.
- `docs/local-test-2026-11-19.md` — the parity test report, written
  after the test passes on GA day.

## Publishing gate (from the railway_template_publishing skill)

1. Local parity test passes, with full command responses read.
2. Secret scan of the whole folder passes (no real passwords, keys,
   or tokens, including tests and example files).
3. Publish only then, and list what is still untested (live Railway
   deploy, until a paid plan is active) on the template page and in
   the README.
4. Never report a pass you did not see, and re-run the test yourself
   after any builder finishes before reporting it.
5. GA day publish is AUTHORIZED (Ahmed, 2026-11-05): build + publish
   straight away, no separate publish approval for this standalone
   template. A failed parity test still holds the publish even on
   GA day — a broken template hurts reputation more than a late one.
6. PG19 and pgvector ship as ONE template. The earlier plan to
   wait for pgvector 0.9.0 was superseded on 2026-11-20: PGDG
   already builds pgvector 0.8.7 for PostgreSQL 19 (verified in
   the pool and in the local parity test), and Ahmed instructed
   not to wait. When pgvector 0.9.0 lands, bump the pin.
