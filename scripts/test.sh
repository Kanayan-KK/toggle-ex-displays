#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
developer=$(xcode-select -p)
case "$developer" in
*CommandLineTools*)
  frameworks="$developer/Library/Developer/Frameworks"
  libraries="$developer/Library/Developer/usr/lib"
  exec swift test \
    -Xswiftc -F -Xswiftc "$frameworks" \
    -Xlinker -F -Xlinker "$frameworks" \
    -Xlinker -rpath -Xlinker "$frameworks" \
    -Xlinker -rpath -Xlinker "$libraries" \
    "$@"
  ;;
*)
  exec swift test "$@"
  ;;
esac
