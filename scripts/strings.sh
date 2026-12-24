#!/bin/zsh
# Merges the texts the compiler found in the code into the string catalog.
# Build the app first, then run: scripts/strings.sh [path to DerivedData]
set -euo pipefail
derived=${1:+${1:A}}
cd ${0:A:h:h}

if [[ -z $derived ]]; then
  candidates=(~/Library/Developer/Xcode/DerivedData/LiveNotch-*(N/om))
  derived=${candidates[1]:-}
fi
data=($derived/Build/Intermediates.noindex/LiveNotch.build/Debug/LiveNotch.build/Objects-normal/*/*.stringsdata(N))
if (( ! $#data )); then
  print -u2 "No extracted texts found, build the Debug app first"
  exit 2
fi

catalog=LiveNotch/Resources/Localizable.xcstrings
work=$(mktemp -d)
trap 'rm -rf $work' EXIT
# xcstringstool takes the table name from the file name, so the copy has to keep it
cp $catalog $work/Localizable.xcstrings
xcrun xcstringstool sync $work/Localizable.xcstrings --stringsdata $data
cp $work/Localizable.xcstrings $catalog
