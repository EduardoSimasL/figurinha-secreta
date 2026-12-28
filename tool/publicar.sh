#!/bin/sh
# Compila o jogo e publica no GitHub Pages (ramo gh-pages, que só guarda o
# resultado da compilação). Uso: sh tool/publicar.sh
set -e
cd "$(dirname "$0")/.."
raiz=$(pwd)
repo=$(basename -s .git "$(git remote get-url origin)")

flutter build web --release --no-web-resources-cdn --pwa-strategy=none \
  --base-href "/$repo/" --dart-define-from-file=config/supabase.json

pasta=$(mktemp -d)
trap 'rm -rf "$pasta"' EXIT
cp -R build/web/. "$pasta"
touch "$pasta/.nojekyll"
cd "$pasta"
git init -q -b gh-pages
git config user.name "$(git -C "$raiz" config user.name)"
git config user.email "$(git -C "$raiz" config user.email)"
git add -A
git commit -q -m "Publica o jogo"
git push -q --force "$(git -C "$raiz" remote get-url origin)" gh-pages
echo "Publicado. O link atualiza em um ou dois minutos."
