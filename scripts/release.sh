#!/bin/zsh
# Builds the disk image of a release: scripts/release.sh
#
# The sources come from the last commit, so nothing that is not in git can get into the app.
# The app is signed with the identity from Local.xcconfig. Without one it is signed ad hoc: it works, but macOS takes
# every new version for another app and asks for the permissions again.
set -euo pipefail
cd ${0:A:h:h}

fail() { print -u2 "release.sh: $1"; exit 1 }

name="Live Notch"
version=$(git show HEAD:Config/Base.xcconfig | sed -n 's/^MARKETING_VERSION = //p')
build=$(git rev-list --count HEAD)
identity=-
[[ -f Local.xcconfig ]] && identity=$(sed -n 's/^CODE_SIGN_IDENTITY = //p' Local.xcconfig)
[[ -z $(git status --porcelain --untracked-files=no) ]] || print -u2 "Changes that are not committed will not be in the image"

# Outside the home folder: the compiler writes the paths of the sources into the app
work=$(mktemp -d)
volume=
tidy() {
  [[ -z $volume ]] || hdiutil detach -quiet -force $volume || true
  rm -rf $work
}
trap tidy EXIT

print "Building $name $version ($build)"
mkdir $work/source
git archive HEAD | tar -x -C $work/source
xcodebuild build -project $work/source/LiveNotch.xcodeproj -scheme LiveNotch -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath $work/build \
  CODE_SIGN_IDENTITY=$identity CURRENT_PROJECT_VERSION=$build DEPLOYMENT_POSTPROCESSING=YES COMPILER_INDEX_STORE_ENABLE=NO \
  &> $work/build.log || { grep -E '(error|warning): ' $work/build.log >&2; fail "It does not build" }
app="$work/build/Build/Products/Release/$name.app"

print "Checking it"
codesign --verify --deep --strict $app
programs=0
for file in $app/**/*(.); do
  kind=$(file -b $file)
  [[ $kind == *Mach-O* ]] || continue
  [[ $(lipo -archs $file) == "x86_64 arm64" ]] || fail "${file:t} is not built for both processors"
  [[ $kind == *executable* ]] || continue
  programs=$(( programs + 1 ))
  [[ $(codesign -d --verbose=2 $file 2>&1) == *flags=*runtime* ]] || fail "${file:t} has no hardened runtime"
  [[ $(codesign -d --entitlements - --xml $file 2>/dev/null) != *get-task-allow* ]] || fail "A debugger could get into ${file:t}"
done
(( programs == 3 )) || fail "There should be the app and its two helpers, not $programs programs"
! grep -rqF -e $HOME -e $work $app || fail "The app remembers a folder of this Mac"

print "Packing the image"
hdiutil create -quiet -volname $name -fs HFS+ -size 200m $work/draft.dmg
volume=$(hdiutil attach -nobrowse -noautoopen $work/draft.dmg 2>/dev/null | sed -n 's|.*\(/Volumes/.*\)|\1|p')
[[ -d $volume ]] || fail "The image does not open"
ditto $app "$volume/$name.app"
ln -s /Applications $volume/Applications
swift scripts/disk-image.swift $volume
rm -rf $volume/.fseventsd
hdiutil detach -quiet $volume
volume=
mkdir -p dist
image=dist/LiveNotch-$version.dmg
hdiutil convert -quiet $work/draft.dmg -format ULMO -ov -o $image
(cd dist && shasum -a 256 ${image:t} | tee ${image:t}.sha256)
print "$image, $(( $(stat -f %z $image) / 1024 )) KB"
