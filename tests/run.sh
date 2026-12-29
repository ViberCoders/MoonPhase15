#!/bin/sh
# Linux: needs clang, libgnustep-base-dev and python3 with ephem.
set -e
cd "$(dirname "$0")"
python3 moon.py
fx=$(mktemp -d)
python3 render.py "$fx/all.gif" && echo "PASS every animation draws"
out=$(mktemp -d)
GCCINC=$(dirname "$(find /usr/lib/gcc -name objc.h | head -1)")/..
clang -c -I.. ../MPMoon.c -o "$out/moon.o"
clang $(gnustep-config --objc-flags | sed 's/-MMD -MP//') -fobjc-runtime=gcc -w -Ishim -I"$GCCINC" -I.. -include shim/UIKit/UIKit.h \
    test.m ../MPStatus.m ../MPSettings.m -x none "$out/moon.o" -o "$out/test" $(gnustep-config --base-libs) -lm
"$out/test"
