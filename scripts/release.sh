#!/bin/bash
# publish the build that is already in dist/. it never builds: what was tested is what ships.
# runs on the mac that holds the Developer ID key. the key never leaves the keychain.
#
#   SIGN_IDENTITY="Developer ID Application: ..." NOTARY_PROFILE=name scripts/build.sh
#   scripts/release.sh
#
# order, so main never offers a cask whose file is not there:
#   1. dist/ must be a signed, notarized build of this exact commit, from a clean checkout
#   2. tag that commit and push the tag
#   3. create the release and upload the zip
#   4. download the zip back and compare its digest
#   5. only then write the cask on main with that digest
# every step is safe to run again. it never replaces an asset that is already there.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$root"
source upstream.env
fail() { echo "release: $*" >&2; exit 2; }
cask=Casks/hilltop-family.rb
[[ "$(git rev-parse --abbrev-ref HEAD)" == main ]] || fail "release from main"
[[ -z "$(git status --porcelain)" ]] || fail "checkout is not clean"
[[ -f dist/build.json ]] || fail "no build in dist/. run scripts/build.sh with SIGN_IDENTITY and NOTARY_PROFILE"

# 1. the build in dist/ and what it was built from
b() { jq -r ".$1" dist/build.json; }
version=$(b version); sha=$(b sha256); zip=$(b archive); built=$(b tap)
tag="hilltop-family-$version-$REVISION"
[[ "$(b signing)" == developer-id ]] || fail "build is not Developer ID signed"
[[ "$(b revision)" == "$REVISION" ]] || fail "build revision is not $REVISION"
[[ "$(b clean)" == true ]] || fail "build came from a dirty checkout"
[[ "$(b upstream)" == "$UPSTREAM_COMMIT" ]] || fail "build is not from the pinned upstream commit"
head=$(git rev-parse HEAD)
if [[ "$built" != "$head" ]]; then
    # a rerun after step 5: HEAD is only the cask commit on top of the build commit
    [[ "$built" == "$(git rev-parse HEAD~1 2>/dev/null)" && "$(git diff --name-only HEAD~1 HEAD)" == "$cask" ]] \
        || fail "dist/ was not built from this commit"
fi
digest() { shasum -a 256 "$1" | cut -d' ' -f1; }
[[ "$(digest "dist/$zip")" == "$sha" ]] || fail "zip digest does not match build.json"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
verify_app() { # the unzipped app must be notarized and stapled
    ditto -x -k "$1" "$tmp/app"
    spctl --assess --type execute -vv "$tmp/app/$APP_NAME.app" 2>&1 | grep -q "source=Notarized Developer ID" || return 1
    xcrun stapler validate "$tmp/app/$APP_NAME.app" >/dev/null
}
verify_app "dist/$zip" || fail "the zipped app is not notarized and stapled"

# 2. the tag, on the commit that was built and reviewed
remote=$(git ls-remote --tags origin "refs/tags/$tag" | cut -f1)
if [[ -z "$remote" ]]; then
    git tag -f "$tag" "$built" >/dev/null
    git push -q origin "refs/tags/$tag"
elif [[ "$remote" != "$built" ]]; then
    fail "tag $tag already points at another commit. bump REVISION in upstream.env"
fi

# 3. the release and its zip. an asset that is already there is never replaced.
if ! gh release view "$tag" >/dev/null 2>&1; then
    gh release create "$tag" --verify-tag --title "Hilltop Family $version ($REVISION)" \
        --notes "Hilltop $version from the family branch of https://github.com/royashbrook/hilltop at $UPSTREAM_COMMIT, a fork of https://github.com/marcus/hilltop, with the mailbox address set at build time. Signed and notarized."
fi
have=$(gh release view "$tag" --json assets --jq '.assets[].name')
for f in "$zip" SHA256SUMS; do
    grep -qxF "$f" <<<"$have" || gh release upload "$tag" "dist/$f"
done

# 4. what a user would download must be the tested zip
gh release download "$tag" --pattern "$zip" --dir "$tmp/dl"
[[ "$(digest "$tmp/dl/$zip")" == "$sha" ]] || fail "the uploaded zip is not the tested one. main is unchanged. delete the release by hand and bump REVISION"

# 5. the cask on main, last
mkdir -p Casks
sed -e "s/@VERSION@/$version,$REVISION/" -e "s/@SHA256@/$sha/" cask.rb.tmpl > "$cask"
if [[ -n "$(git status --porcelain "$cask")" ]]; then
    git add "$cask"
    git commit -q -m "hilltop-family $version,$REVISION"
fi
git push -q origin main
echo "released $tag: zip $sha, cask at $(git rev-parse HEAD)"
