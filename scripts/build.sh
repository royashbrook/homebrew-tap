#!/bin/bash
# build Hilltop Family from the pinned upstream source, plus the small patches in patches/.
#
#   scripts/build.sh            test, build, ad hoc signature. what ci runs.
#   SIGN_IDENTITY=... NOTARY_PROFILE=... scripts/build.sh
#                               the same, then Developer ID signature, notarization and staple.
#
# steps: fetch the pinned commit, apply patches/, run upstream's go tests and vet, let upstream's own
# mac-package.sh build and check the app, swap in a helper built with our mailbox address,
# set our bundle id and name, sign, zip. output lands in dist/.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd -P)
source "$root/upstream.env"
fail() { echo "build: $*" >&2; exit 2; }
work="$root/.work"; src="$work/src"; out="$root/dist"
rm -rf "$out"; mkdir -p "$work" "$out"

# 1. the pinned source, verified by commit
if [[ ! -d "$src/.git" ]]; then
    git clone -q --depth 1 --branch "$UPSTREAM_TAG" "$UPSTREAM_REPO" "$src"
fi
[[ "$(git -C "$src" rev-parse HEAD)" == "$UPSTREAM_COMMIT" ]] || fail "upstream is not the pinned commit"
# every build starts from the bare commit: no leftover patch, no stale build products
git -C "$src" checkout -q . && git -C "$src" clean -ffdxq   # -ff: swift's build folder holds nested checkouts
[[ -z "$(git -C "$src" status --porcelain --ignored)" ]] || fail "upstream checkout is not clean"
version=$(source "$src/packaging/macos/version.env"; echo "$HILLTOP_VERSION")
[[ "v$version" == "$UPSTREAM_TAG" ]] || fail "upstream version $version does not match $UPSTREAM_TAG"

# 2. our patches. each one is small and named for what it does. the checkout is restored on exit.
trap 'git -C "$src" checkout -q . 2>/dev/null' EXIT
for p in "$root"/patches/*.patch; do
    git -C "$src" apply --check "$p" || fail "$(basename "$p") no longer applies to the pinned commit"
    git -C "$src" apply "$p"
done

# 3. upstream's own checks, on the patched source
(cd "$src" && go vet -p 2 ./... && go test -p 2 ./...)
# and upstream's launch option tests, which pin the default drafts folder and an explicit --state
(cd "$src" && swift test --package-path mac --disable-keychain --disable-netrc -j 2 --filter LaunchOptionsTests)

# 4. upstream's own package build (ad hoc), which verifies the pinned Sparkle and the binaries
rm -rf "$work/pkg"
(cd "$src" && ./scripts/mac-package.sh local --output "$work/pkg") >/dev/null

# 4. the helper again, same flags as upstream plus the one documented linker setting
(cd "$src" && GOMAXPROCS=2 CGO_ENABLED=0 GOOS=darwin GOARCH=arm64 go build -p 2 -trimpath -buildvcs=false \
    -ldflags="-s -w -buildid= -X github.com/marcus/hilltop/internal/relay.ApprovedOrigin=$MAILBOX_ORIGIN" \
    -o "$work/hilltop" ./cmd/hilltop)
if LC_ALL=C grep -aEq '/Users/|/Volumes/|/home/|/private/(tmp|var)/' "$work/hilltop"; then fail "helper retains a build path"; fi
LC_ALL=C grep -aqF "$MAILBOX_ORIGIN" "$work/hilltop" || fail "helper does not carry $MAILBOX_ORIGIN"
# the default state folder must be ours, so this build never opens upstream's chats or drafts
probe=$(mktemp -d)
HOME="$probe" "$work/hilltop" --json init --owner probe --agent probe >/dev/null
[[ -f "$probe/.local/state/hilltop-family/state.json" && ! -e "$probe/.local/state/hilltop" ]] || fail "helper default state is not hilltop-family"
# and an explicit --state still wins
HOME="$probe" "$work/hilltop" --state "$probe/explicit" --json init --owner probe --agent probe >/dev/null
[[ -f "$probe/explicit/state.json" ]] || fail "helper ignored an explicit --state"
rm -rf "$probe"
# the app's drafts folder is pinned by the swift test in step 3, on this same patched tree

# 5. our app: upstream's bundle, our helper, our id and name
app="$out/$APP_NAME.app"
ditto "$work/pkg/Hilltop.app" "$app"
install -m 755 "$work/hilltop" "$app/Contents/Helpers/hilltop"
strip -S "$app/Contents/Helpers/hilltop"
plist="$app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$plist"
plutil -replace CFBundleName -string "$APP_NAME" "$plist"
plutil -replace CFBundleDisplayName -string "$APP_NAME" "$plist"
plutil -replace CFBundleVersion -string "$(plutil -extract CFBundleVersion raw "$plist").$REVISION" "$plist"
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
zip="Hilltop-Family-$version-$REVISION.zip"
ditto -c -k --norsrc --keepParent "$app" "$out/$zip"
(cd "$out" && shasum -a 256 "$zip" > SHA256SUMS)
# the build records which tap commit made it, and whether that checkout was clean
tap=$(git -C "$root" rev-parse HEAD 2>/dev/null || echo none)
clean=true; [[ -z "$(git -C "$root" status --porcelain 2>/dev/null)" ]] || clean=false
printf '{"version":"%s","revision":"%s","signing":"%s","archive":"%s","sha256":"%s","upstream":"%s","tap":"%s","clean":%s}\n' \
    "$version" "$REVISION" "$mode" "$zip" "$(cut -d' ' -f1 "$out/SHA256SUMS")" "$UPSTREAM_COMMIT" "$tap" "$clean" | tee "$out/build.json"
