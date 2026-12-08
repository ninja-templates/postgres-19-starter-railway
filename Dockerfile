# syntax=docker/dockerfile:1
# PostgreSQL 19 + pgvector — the official PostgreSQL 19 image
# plus pgvector built from source.
#
# Base: postgres:19.0, the official Docker Hub image, pinned
# by tag and amd64 digest below. pgvector 1.0.0 is built from
# source (pinned by commit below) because PGDG had not
# packaged 1.0.0 when it shipped on 2026-12-08; earlier
# builds took pgvector from PGDG. Versions are pinned
# exactly; a patch release (19.1, pgvector 1.0.1) is a
# deliberate bump of those pins, never a silent drift.
#
# History: this template first shipped on 2026-11-20 with its
# own debian + PGDG image, because the official postgres:19
# image did not exist yet when PostgreSQL 19 went GA on
# 2026-11-19. It moved to the official postgres image the day
# the Docker Hub tags landed (2026-11-20), adding pgvector
# from PGDG. On 2026-11-23 it moved to the pgvector project's
# image (Ahmed's call): the more trustworthy base for a
# template other people deploy, and one less install step.
# On 2026-11-27 it moved back to the official image plus
# pgvector from PGDG (Ahmed's call, reversing 2026-11-23):
# he prefers the official base image. The PostgreSQL and
# pgvector packages underneath are the same PGDG builds
# either way, and the entrypoint lineage is unchanged, so the
# init and volume contracts are the same throughout.
#
# This Dockerfile is the build source for the prebuilt image
# ghcr.io/ninja-templates/postgres-19-pgvector:19.0, built by
# GitHub Actions; the Railway template references that image,
# not a repo build. Bump rule: when a pgvector or PostgreSQL
# patch lands, bump the pin below, rebuild the image, retest
# live, then update the template's image digest. The
# 2026-12-08 bump took pgvector 0.8.7 (PGDG) to 1.0.0
# (source build, PGDG had not packaged it yet) and added
# the X25519MLKEM768 hybrid group to the TLS wrapper.

FROM postgres:19.0@sha256:3fb624f672a1cb628d0bdc0f533cffad31345421eedf16ab1f85ed1ea0d07d2e

# pgvector 1.0.0, built from source and pinned by commit.
# PGDG had not packaged 1.0.0 when it shipped on 2026-12-08
# (the pool still carried 0.8.7), so the extension is built
# the same way the pgvector project's own image builds it:
# make against the PostgreSQL 19 server headers, install,
# then purge the build tools. Pin: tag v1.0.0, commit
# 5ffa949c3f286ec8fe3b37ec4c17dd24d2522afc. curl, openssl
# and ca-certificates serve the template's own extras: TLS
# certificate generation and dump downloads.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        curl openssl ca-certificates \
        build-essential postgresql-server-dev-19 git \
    && git clone --depth 1 --branch v1.0.0 \
        https://github.com/pgvector/pgvector.git /tmp/pgvector \
    && cd /tmp/pgvector \
    && test "$(git rev-parse HEAD)" = "5ffa949c3f286ec8fe3b37ec4c17dd24d2522afc" \
    && make \
    && make install \
    && cd / && rm -rf /tmp/pgvector \
    && apt-get purge -y build-essential postgresql-server-dev-19 git \
    && apt-get autoremove -y \
    && rm -rf /var/lib/apt/lists/*

# Fail the BUILD, not the deploy, if the stack is not exactly
# what this template promises: PostgreSQL 19.0, pgvector
# 1.0.0, and a server that accepts the post-quantum hybrid
# TLS group the wrapper configures (X25519MLKEM768, which
# needs the trixie OpenSSL 3.5 in this base image).
RUN postgres --version | grep -q 'PostgreSQL) 19.0' \
    && grep -q "default_version = '1.0.0'" /usr/share/postgresql/19/extension/vector.control \
    && curl --version > /dev/null \
    && openssl version > /dev/null \
    && mkdir -p /tmp/pgtest && chown postgres:postgres /tmp/pgtest \
    && gosu postgres /usr/lib/postgresql/19/bin/initdb -D /tmp/pgtest/data >/dev/null 2>&1 \
    && gosu postgres /usr/lib/postgresql/19/bin/pg_ctl -D /tmp/pgtest/data -l /tmp/pgtest/log -o "-c ssl_groups='X25519MLKEM768:X25519:prime256v1:secp384r1' -k /tmp/pgtest -p 55432" start >/dev/null 2>&1 \
    && gosu postgres /usr/lib/postgresql/19/bin/psql -h /tmp/pgtest -p 55432 -tAc "SHOW ssl_groups" | grep -q X25519MLKEM768 \
    && gosu postgres /usr/lib/postgresql/19/bin/pg_ctl -D /tmp/pgtest/data stop >/dev/null 2>&1 \
    && rm -rf /tmp/pgtest

# The official entrypoint runs everything in
# /docker-entrypoint-initdb.d once, at first start on an empty
# data directory. 10-pgvector.sql creates the vector extension in
# the application database (POSTGRES_DB); 20-import-dump.sh
# applies an optional user-supplied dump (see its header).
COPY initdb.d/10-pgvector.sql /docker-entrypoint-initdb.d/10-pgvector.sql
COPY initdb.d/20-import-dump.sh /docker-entrypoint-initdb.d/20-import-dump.sh

# The wrapper adds TLS (self-signed certificate, PG_SSL=off
# disables it) and then hands over to the official entrypoint.
# The chmod guards against push routes that drop executable
# bits: a non-executable init script is silently sourced instead
# of run, and a non-executable entrypoint does not start at all.
COPY docker-entrypoint-wrapper.sh /usr/local/bin/docker-entrypoint-wrapper.sh
RUN chmod +x /usr/local/bin/docker-entrypoint-wrapper.sh \
        /docker-entrypoint-initdb.d/20-import-dump.sh

ENTRYPOINT ["docker-entrypoint-wrapper.sh"]
CMD ["postgres"]
