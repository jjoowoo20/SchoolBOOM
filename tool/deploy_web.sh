#!/usr/bin/env bash
# 웹 버전을 빌드해서 https://jjoowoo20.github.io/SchoolBOOM/ 에 올린다.
# 프로젝트 폴더의 Git Bash에서: bash tool/deploy_web.sh
set -euo pipefail
export MSYS_NO_PATHCONV=1 # Git Bash가 /SchoolBOOM/을 윈도우 경로로 바꾸지 않게
# 시험용 서버가 쓰는 build/web은 건드리지 않게 따로 만든다
out=build/web_deploy
# 새로 추가한 패키지가 빠진 예전 목록을 다시 쓰는 일이 있어서 캐시를 지운다
rm -rf .dart_tool/flutter_build
flutter build web --release --no-wasm-dry-run --base-href /SchoolBOOM/ --output "$out"
unset MSYS_NO_PATHCONV
grep -q 'base href="/SchoolBOOM/"' "$out/index.html"
url=$(git remote get-url origin)
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
git clone -q --depth 1 --branch gh-pages "$url" "$dir"
find "$dir" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
cp -r "$out/." "$dir/"
rm -f "$dir/.last_build_id"
touch "$dir/.nojekyll"
git -C "$dir" add -A
git -C "$dir" diff --cached --quiet && { echo "바뀐 것이 없어요"; exit 0; }
git -C "$dir" commit -q -m "웹 버전 배포"
git -C "$dir" push -q origin gh-pages
echo "올렸어요. 1~2분 뒤 반영돼요."
