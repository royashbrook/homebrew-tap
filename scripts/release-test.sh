#!/bin/bash
# check for release.sh. a copy of this repo, a local bare repo as origin, and a stub gh.
# no network, no signing, no real release. the stub can fail at a named step.
#
# it runs twice: "fresh" with no cask in the repo (before the first release) and "seeded" with
# an older cask already committed (every release after that).
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd -P)
if [ $# = 0 ]; then "$0" fresh && "$0" seeded; exit $?; fi
mode=$1
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
fails=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fails=$((fails + 1)); }

# a stub gh: releases are folders under $GH_STORE. FAIL_AT=create|upload|download exits 42 there.
mkdir -p "$t/bin" "$t/store"
cat > "$t/bin/gh" <<'STUB'
#!/bin/bash
[ "$1" = release ] || exit 64
op=$2; tag=$3; shift 3; r="$GH_STORE/$tag"
[ "${FAIL_AT:-}" = "$op" ] && exit 42
case "$op" in
  view) [ -d "$r" ] || exit 1; case "$*" in *assets*) ls "$r";; esac ;;
  create) mkdir "$r" ;;
  upload) [ -e "$r/$(basename "$1")" ] && exit 1; cp "$1" "$r/" ;;
  download) while [ $# -gt 0 ]; do case "$1" in --pattern) p=$2; shift 2;; --dir) d=$2; shift 2;; *) shift;; esac; done
            mkdir -p "$d"; cp "$r/$p" "$d/" ;;
esac
STUB
# the fake zip is not an app, so the three tools release.sh uses to check one are stubbed on PATH.
# release.sh itself has no switch to skip that check.
printf '#!/bin/bash\nmkdir -p "${@: -1}"\n' > "$t/bin/ditto"
printf '#!/bin/bash\necho "source=Notarized Developer ID"\n' > "$t/bin/spctl"
printf '#!/bin/bash\nexit 0\n' > "$t/bin/xcrun"
chmod 755 "$t/bin"/*

# the repo under test: this tree, committed, with a bare origin
git init -q --bare "$t/origin.git"
mkdir "$t/repo"; (cd "$here" && git ls-files -z --cached --others --exclude-standard | xargs -0 -I{} rsync -R {} "$t/repo/")
cd "$t/repo"
rm -rf Casks
if [ "$mode" = seeded ]; then
  mkdir Casks
  sed -e 's/@VERSION@/0.6.0,9/' -e "s/@SHA256@/$(printf 'a%.0s' {1..64})/" cask.rb.tmpl > Casks/hilltop-home.rb
fi
git init -q -b main; git add -A
git -c user.name=t -c user.email=t@t commit -q -m base
git remote add origin "$t/origin.git"; git push -q origin main
base=$(git rev-parse HEAD)
source upstream.env

# the version under test is the one upstream.env pins
ver=${UPSTREAM_TAG#v}

mkdist() { # a fake tested build of commit $1 whose zip holds the text $2
  rm -rf dist; mkdir dist
  printf '%s' "$2" > "dist/Hilltop-Home-$ver-$REVISION.zip"
  sha=$(shasum -a 256 "dist/Hilltop-Home-$ver-$REVISION.zip" | cut -d' ' -f1)
  (cd dist && shasum -a 256 "Hilltop-Home-$ver-$REVISION.zip" > SHA256SUMS)
  printf '{"version":"%s","revision":"%s","signing":"developer-id","archive":"Hilltop-Home-%s-%s.zip","sha256":"%s","upstream":"%s","tap":"%s","clean":true}\n' \
    "$ver" "$REVISION" "$ver" "$REVISION" "$sha" "$UPSTREAM_COMMIT" "$1" > dist/build.json
}
rel() { PATH="$t/bin:$PATH" GH_STORE="$t/store" GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t scripts/release.sh >"$t/out" 2>&1; }
tag="hilltop-home-$ver-$REVISION"
origin_main() { git ls-remote origin refs/heads/main | cut -f1; }
origin_tag() { git ls-remote origin "refs/tags/$tag" | cut -f1; }

mkdist "$base" "tested bytes"

FAIL_AT=create rel; code=$?
[ "$code" != 0 ] && ok "a failed release create stops the run" || bad "a failed release create stops the run"
[ "$(origin_main)" = "$base" ] && ok "main is unchanged after that failure" || bad "main moved before the asset existed"
cask_untouched() { [ -z "$(git status --porcelain -- Casks/hilltop-home.rb)" ] && [ "$(git rev-parse HEAD)" = "$base" ]; }
cask_untouched && ok "the cask is as it was" || bad "the cask changed before the asset existed"
[ "$(origin_tag)" = "$base" ] && ok "the tag is on the built commit" || bad "tag is not on the built commit"

FAIL_AT=upload rel; code=$?
[ "$code" != 0 ] && [ "$(origin_main)" = "$base" ] && cask_untouched && ok "a failed upload also leaves main and the cask unchanged" || bad "failed upload moved main or the cask"

rel; code=$?
[ "$code" = 0 ] && ok "a rerun finishes the release" || { bad "a rerun finishes the release"; sed 's/^/  /' "$t/out"; }
[ "$(cat "$t/store/$tag/Hilltop-Home-$ver-$REVISION.zip")" = "tested bytes" ] && ok "the release holds the tested zip" || bad "release zip differs"
grep -q "sha256 \"$sha\"" Casks/hilltop-home.rb && grep -q "version \"$ver,$REVISION\"" Casks/hilltop-home.rb && ok "the cask carries that digest and version" || bad "cask content"
[ "$(origin_main)" = "$(git rev-parse HEAD)" ] && [ "$(git rev-parse HEAD~1)" = "$base" ] && ok "main moved by the one cask commit" || bad "main after release"
[ "$(origin_tag)" = "$base" ] && ok "the tag still names the built commit, not the cask commit" || bad "tag moved"

after=$(origin_main)
rel; code=$?
[ "$code" = 0 ] && [ "$(origin_main)" = "$after" ] && ok "running it again changes nothing" || bad "second full run changed something"

# different bytes under the same revision must never replace the published asset
mkdist "$base" "other bytes"
rel; code=$?
[ "$code" != 0 ] && [ "$(cat "$t/store/$tag/Hilltop-Home-$ver-$REVISION.zip")" = "tested bytes" ] && ok "a different zip cannot replace the published one" || bad "published asset was replaced"
[ "$(origin_main)" = "$after" ] && ok "and main stays put" || bad "main moved on the refused zip"

# refusals
mkdist "0000000000000000000000000000000000000000" "tested bytes"
rel; [ $? != 0 ] && ok "a build from another commit is refused" || bad "foreign build accepted"
mkdist "$base" "tested bytes"; echo x >> dist/Hilltop-Home-$ver-$REVISION.zip
rel; [ $? != 0 ] && ok "a zip that no longer matches its digest is refused" || bad "tampered zip accepted"

[ "$fails" = 0 ] && echo "release ok ($mode)" || { echo "$fails failed ($mode)"; exit 1; }
