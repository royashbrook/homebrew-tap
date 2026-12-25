#!/bin/bash
# build Hilltop Home from the pinned commit of marcus's hilltop.
#
#   scripts/build.sh            test, build, ad hoc signature. what ci runs.
#   SIGN_IDENTITY=... NOTARY_PROFILE=... scripts/build.sh
#                               the same, then Developer ID signature, notarization and staple.
#
# steps: fetch the pinned commit, run its go and mac tests, let upstream's own
# mac-package.sh build and check the app, swap in a command built with our server address,
# set our bundle id and name on the app and on its share extension, sign, zip. output lands in dist/.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd -P)
source "$root/upstream.env"
fail() { echo "build: $*" >&2; exit 2; }
work="$root/.work"; src="$work/src"; out="$root/dist"
rm -rf "$out"; mkdir -p "$work" "$out"

# 1. the pinned source, verified by commit
[[ -d "$src/.git" ]] || git init -q "$src"
if [[ "$(git -C "$src" rev-parse -q --verify HEAD 2>/dev/null)" != "$UPSTREAM_COMMIT" ]]; then
    git -C "$src" fetch -q --depth 1 "$UPSTREAM_REPO" "$UPSTREAM_COMMIT"
    git -C "$src" checkout -q -f --detach FETCH_HEAD
fi
[[ "$(git -C "$src" rev-parse HEAD)" == "$UPSTREAM_COMMIT" ]] || fail "source is not the pinned commit"
# every build starts from the bare commit: no leftover edit, no stale build products
git -C "$src" checkout -q . && git -C "$src" clean -ffdxq   # -ff: swift's build folder holds nested checkouts
[[ -z "$(git -C "$src" status --porcelain --ignored)" ]] || fail "source checkout is not clean"
version=$(source "$src/packaging/macos/version.env"; echo "$HILLTOP_VERSION")
[[ "v$version" == "$UPSTREAM_TAG" ]] || fail "source version $version does not match $UPSTREAM_TAG"

# 3. the source's own checks
(cd "$src" && go vet -p 2 ./... && go test -p 2 ./...)
# and its mac tests, which hold a whole meeting through a real server with the command
(cd "$src" && make build >/dev/null && HILLTOP_TEST_HELPER="$src/bin/hilltop" swift test --package-path mac --disable-keychain --disable-netrc -j 2)

# 4. upstream's own package build (ad hoc), which verifies the pinned Sparkle and the binaries
rm -rf "$work/pkg"
(cd "$src" && ./scripts/mac-package.sh local --output "$work/pkg") >/dev/null

# 4. the command again, upstream's own flags with our server and our own chats folder
pkg=github.com/marcus/hilltop/internal/meet
(cd "$src" && GOMAXPROCS=2 CGO_ENABLED=0 GOOS=darwin GOARCH=arm64 go build -p 2 -trimpath -buildvcs=false \
    -ldflags="-s -w -buildid= -X $pkg/client.DefaultServer=$SERVER -X $pkg/cli.ProfileName=$PROFILE_NAME" \
    -o "$work/hilltop" ./cmd/hilltop)
if LC_ALL=C grep -aEq '/Users/|/Volumes/|/home/|/private/(tmp|var)/' "$work/hilltop"; then fail "command retains a build path"; fi
# the probe: a home that already has a stock hilltop profile pointed at some other server.
# the plain build from step 3 stands in for the stock command.
probe=$(mktemp -d)
server_of() { HOME="$probe" HILLTOP_HOME= "$1" --json name | plutil -extract server raw -; }
HOME="$probe" HILLTOP_HOME= "$src/bin/hilltop" --json server use https://stock.invalid >/dev/null
[[ "$(server_of "$src/bin/hilltop")" == https://stock.invalid ]] || fail "the probe's stock profile did not take its server"
# ours starts its chats on our server all the same, in its own folder, and leaves the stock one alone
[[ "$(server_of "$work/hilltop")" == "$SERVER" ]] || fail "command does not default to $SERVER beside a stock profile"
[[ -d "$probe/.local/share/$PROFILE_NAME" ]] || fail "command did not use its own folder $PROFILE_NAME"
[[ "$(server_of "$src/bin/hilltop")" == https://stock.invalid ]] || fail "command changed the stock profile"
# and choosing a server in ours does not reach the stock one either
HOME="$probe" HILLTOP_HOME= "$work/hilltop" --json server use https://ours.invalid >/dev/null
[[ "$(server_of "$src/bin/hilltop")" == https://stock.invalid ]] || fail "a server chosen in ours reached the stock profile"
# the server it runs must know --closed, the other change our branch carries
"$work/hilltop" server run --help | grep -q -- '--closed' || fail "command has no --closed"
rm -rf "$probe"

# 5. our app: upstream's bundle, our helper, our id, name and chats folder
app="$out/$APP_NAME.app"
ditto "$work/pkg/Hilltop.app" "$app"
install -m 755 "$work/hilltop" "$app/Contents/Helpers/hilltop"
strip -S "$app/Contents/Helpers/hilltop"
plist="$app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$plist"
plutil -replace CFBundleName -string "$APP_NAME" "$plist"
plutil -replace CFBundleDisplayName -string "$APP_NAME" "$plist"
plutil -replace CFBundleVersion -string "$(plutil -extract CFBundleVersion raw "$plist").$REVISION" "$plist"
plutil -replace CFBundleURLTypes.0.CFBundleURLName -string "$BUNDLE_ID.open" "$plist"
# the share extension the same way: our id under the app's, our name, the app's build number. it
# reads its chats folder from its own Info.plist, and its sandbox opens that one folder, so both
# get ours. the entitlements are the ones upstream signed it with, changed in that one place.
share="$app/Contents/PlugIns/HilltopShare.appex"; splist="$share/Contents/Info.plist"; rights="$work/share.entitlements"
folder='com\.apple\.security\.temporary-exception\.files\.home-relative-path\.read-write'
[[ -d "$share" ]] || fail "upstream's bundle has no share extension"
codesign -d --entitlements - --xml "$share" 2>/dev/null > "$rights"
[[ "$(plutil -extract "$folder.0" raw "$rights")" == "/$(plutil -extract HilltopProfile raw "$splist")/" ]] || fail "the share extension is not the one this script knows"
plutil -replace CFBundleIdentifier -string "$BUNDLE_ID.share" "$splist"
plutil -replace CFBundleName -string "$APP_NAME" "$splist"
plutil -replace CFBundleDisplayName -string "$APP_NAME" "$splist"
plutil -replace CFBundleVersion -string "$(plutil -extract CFBundleVersion raw "$plist")" "$splist"
plutil -replace HilltopProfile -string ".local/share/$PROFILE_NAME" "$splist"
plutil -replace "$folder" -json "[\"/.local/share/$PROFILE_NAME/\"]" "$rights"
# nothing may still carry the stock id
if cat "$plist" "$splist" "$rights" | grep 'com\.opentangle' >&2; then fail "the stock id is still in the app"; fi
# in-app updates stay off. this build updates through brew.
[[ "$(plutil -extract HilltopUpdatesEnabled raw "$plist")" == false ]] || fail "in-app updates must be off"
cp "$src/LICENSE" "$app/Contents/Resources/Hilltop-LICENSE"
xattr -cr "$app"

# 6. sign inside-out, the same order upstream uses. never --deep.
sign=(--force --sign -); mode=adhoc
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
    [[ -n "${NOTARY_PROFILE:-}" ]] || fail "SIGN_IDENTITY needs NOTARY_PROFILE"
    sign=(--force --sign "$SIGN_IDENTITY" --options runtime --timestamp); mode=developer-id
fi
c="$app/Contents"
while IFS= read -r -d '' f; do
    if file -b "$f" | grep -q 'Mach-O'; then codesign "${sign[@]}" "$f"; fi
done < <(find "$c/Frameworks" -type f -print0)
while IFS= read -r -d '' d; do codesign "${sign[@]}" "$d"; done \
    < <(find "$c/Frameworks" -depth -type d \( -name '*.xpc' -o -name '*.app' -o -name '*.framework' \) -print0)
codesign "${sign[@]}" "$c/MacOS/HilltopUpdate"
codesign "${sign[@]}" --identifier "$BUNDLE_ID.helper" "$c/Helpers/hilltop"
codesign "${sign[@]}" --entitlements "$rights" "$share"
codesign "${sign[@]}" "$app"
codesign --verify --deep --strict "$app"

# 7. notarize and staple, only with a real identity
if [[ $mode == developer-id ]]; then
    ditto -c -k --norsrc --keepParent "$app" "$work/submit.zip"
    xcrun notarytool submit "$work/submit.zip" --keychain-profile "$NOTARY_PROFILE" --wait --output-format plist > "$work/notary.plist"
    [[ "$(plutil -extract status raw "$work/notary.plist")" == Accepted ]] || fail "notarization was not accepted"
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
    spctl --assess --type execute -vv "$app"
fi

# 8. the zip and its digest
zip="Hilltop-Home-$version-$REVISION.zip"
ditto -c -k --norsrc --keepParent "$app" "$out/$zip"
(cd "$out" && shasum -a 256 "$zip" > SHA256SUMS)
# the build records which tap commit made it, and whether that checkout was clean
tap=$(git -C "$root" rev-parse HEAD 2>/dev/null || echo none)
clean=true; [[ -z "$(git -C "$root" status --porcelain 2>/dev/null)" ]] || clean=false
printf '{"version":"%s","revision":"%s","signing":"%s","archive":"%s","sha256":"%s","upstream":"%s","tap":"%s","clean":%s}\n' \
    "$version" "$REVISION" "$mode" "$zip" "$(cut -d' ' -f1 "$out/SHA256SUMS")" "$UPSTREAM_COMMIT" "$tap" "$clean" | tee "$out/build.json"
