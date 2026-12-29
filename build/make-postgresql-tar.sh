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

echo "== 2b. bundle pg_search BLAS runtime (libopenblas / libgfortran / libquadmath) =="
# pg_search.so NEEDED libopenblas.so.0；该库并非所有 fnOS 主机默认安装（缺库时
# shared_preload_libraries 预加载失败，postgres 直接起不来），必须随包分发。
# 用 Debian bookworm 官方包，与本机 glibc 2.36 / fnOS 1.2.1200 匹配。
MIRROR="${MIRROR:-https://deb.debian.org/debian}"
mkdir -p "$OUT/debs"
for path in \
  "pool/main/o/openblas/libopenblas0-pthread_0.3.21+ds-4_amd64.deb" \
  "pool/main/g/gcc-12/libgfortran5_12.2.0-14+deb12u1_amd64.deb" \
  "pool/main/g/gcc-12/libquadmath0_12.2.0-14+deb12u1_amd64.deb"; do
  f="$OUT/debs/$(basename "$path")"
  [[ -s "$f" ]] || curl -sL -m 600 -x "$PROXY" "$MIRROR/$path" -o "$f"
done
TMP=$(mktemp -d)
dpkg -x "$OUT"/debs/libopenblas0-pthread_*.deb "$TMP"
dpkg -x "$OUT"/debs/libgfortran5_*.deb "$TMP"
dpkg -x "$OUT"/debs/libquadmath0_*.deb "$TMP"
# -L 解引用 symlink，按 SONAME 命名落地到 lib/（与 pg_search.so 同目录）
cp -L "$TMP"/usr/lib/x86_64-linux-gnu/openblas-pthread/libopenblas.so.0 "$TDIR/lib/libopenblas.so.0"
cp -L "$TMP"/usr/lib/x86_64-linux-gnu/libgfortran.so.5 "$TDIR/lib/libgfortran.so.5"
cp -L "$TMP"/usr/lib/x86_64-linux-gnu/libquadmath.so.0 "$TDIR/lib/libquadmath.so.0"
rm -rf "$TMP"
chmod 755 "$TDIR/lib/libopenblas.so.0" "$TDIR/lib/libgfortran.so.5" "$TDIR/lib/libquadmath.so.0"
# dlopen 的扩展依赖按自身 RUNPATH 解析：设为 $ORIGIN（即 pgsql/lib，库与扩展同目录）
for so in "$TDIR/lib/pg_search.so" "$TDIR/lib/libopenblas.so.0" "$TDIR/lib/libgfortran.so.5" "$TDIR/lib/libquadmath.so.0"; do
  patchelf --set-rpath '$ORIGIN' "$so"
done
# 依赖自检：任何 not found 都让构建失败
for f in "$TDIR/bin/postgres" "$TDIR/lib/pg_search.so" "$TDIR/lib/vector.so"; do
  if ldd "$f" | grep -q "not found"; then
    echo "MISSING DEPS in $f"; ldd "$f" | grep "not found"; exit 1
  fi
done
ls -la "$TDIR/lib/libopenblas.so.0" "$TDIR/lib/libgfortran.so.5" "$TDIR/lib/libquadmath.so.0"

echo "== 3. pack postgresql.tar.xz =="
cd "$STAGE"
tar -cJf "$OUT/postgresql.tar.xz" "$(basename "$TDIR")"
ls -la "$OUT/postgresql.tar.xz"
echo "TAR-DONE — put postgresql.tar.xz into FPK app/ payload"
