#!/usr/bin/env bash
# 从上游 K40_Win11 拉取全部 alioth UEFI 镜像，并按 artifacts/SHA256SUMS.txt 校验
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE="${BASE:-https://raw.githubusercontent.com/zhishixuebao-0791/K40_Win11/main/UEFI-Images}"
OUT="${OUT:-$ROOT/artifacts/uefi}"
LIST="$ROOT/artifacts/SHA256SUMS.txt"

mkdir -p "$OUT"
count=0
while read -r hash name; do
  [ -z "${name:-}" ] && continue
  printf '→ %s\n' "$name"
  curl -fL --retry 3 --retry-delay 2 -o "$OUT/$name" "$BASE/$name"
  echo "$hash  $OUT/$name" | sha256sum -c -
  count=$((count + 1))
done < "$LIST"

echo "完成：$count 个镜像 → $OUT"
