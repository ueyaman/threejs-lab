#!/usr/bin/env bash
# 公開するファイルだけを dist/ に集める。
# git に入っているものだけを写すので、ライセンス素材などの git 管理外は載らない。
# 対象: 直下の HTML / assets/ / docs/ の画像・動画 (メモの .md は載せない)
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf dist
mkdir dist
git ls-files -z -- ':(glob)*.html' 'assets/' \
  ':(glob)docs/**/*.mp4' ':(glob)docs/**/*.png' ':(glob)docs/**/*.jpg' ':(glob)docs/**/*.webp' \
  | tar --null -T - -cf - | tar -xf - -C dist
echo "dist: $(find dist -type f | wc -l) files"
