#!/bin/bash
# Build script: regenerate postgresql.tar.xz (self-contained PG17 + pg_search + vector)
# Run on the target fnOS host (Debian 12, x86_64) with network proxy if needed.
# Usage: bash make-postgresql-tar.sh [output-dir]
set -euo pipefail
PROXY="${PROXY:-http://192.168.110.7:7899}"
OUT="${1:-/vol1/1000/pg17fpk}"
VER=17.12.0
STAGE="$OUT/stage"
rm -rf "$STAGE" && mkdir -p "$STAGE" && cd "$STAGE"

echo "== 1. download theseus-rs relocatable PG17.12 =="
curl -sL -m 600 -x "$PROXY" \
  "https://github.com/theseus-rs/postgresql-binaries/releases/download/${VER}/postgresql-${VER}-x86_64-unknown-linux-gnu.tar.gz" \
  -o pg.tar.gz
tar -xzf pg.tar.gz
TDIR=$(find . -maxdepth 1 -type d -name "postgresql*" | head -1)
echo "tree: $TDIR"

echo "== 2. overlay pg_search 0.25.11 + pgvector 1.0.0 (from ParadeDB/pgdg debs) =="
# debs: postgresql-17-pg-search_0.25.11-1PARADEDB-bookworm_amd64.deb (ParadeDB release)
#       postgresql-17-pgvector_1.0.0-1.pgdg12+1_amd64.deb          (pgdg apt)
# extract .so from lib/ and control/sql from share/extension/
for deb in "$OUT"/debs/*.deb; do
  TMP=$(mktemp -d)
  dpkg -x "$deb" "$TMP"
  cp -a "$TMP"/usr/lib/postgresql/17/lib/*.so "$TDIR/lib/" 2>/dev/null || true
  cp -a "$TMP"/usr/share/postgresql/17/extension/* "$TDIR/share/extension/" 2>/dev/null || true
  rm -rf "$TMP"
done
ls "$TDIR/lib" | grep -E "pg_search|vector"
ls "$TDIR/share/extension" 2>/dev/null | grep -cE "pg_search|vector" || ls "$TDIR/share/extension" | grep -cE "pg_search|vector"

echo "== 3. pack postgresql.tar.xz =="
cd "$STAGE"
tar -cJf "$OUT/postgresql.tar.xz" "$(basename "$TDIR")"
ls -la "$OUT/postgresql.tar.xz"
echo "TAR-DONE — put postgresql.tar.xz into FPK app/ payload"
