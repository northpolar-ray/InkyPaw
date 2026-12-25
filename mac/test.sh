#!/bin/zsh
# ./test.sh runs offline checks. ./test.sh --live also exercises the floating windows.
set -euo pipefail
cd "${0:A:h}"
mkdir -p build
flags=(-target "$(uname -m)-apple-macos14.0" -swift-version 5 -O -whole-module-optimization)
rig=(Sources/{Rig,Behavior,Motion}.swift)
toy=($rig Sources/{Wool,Yarn}.swift)
files=(Sources/*.swift)
if [[ "${1:-}" == "--live" ]]; then
    [[ -e build/InkyPaw.app ]] || ./build.sh
    testApp=build/InkyPawQA.app
    ditto build/InkyPaw.app "$testApp"
    plutil -replace CFBundleIdentifier -string io.github.northpolar-ray.InkyPaw.QA "$testApp/Contents/Info.plist"
    swiftc $flags -module-name InkyPaw -D LIVE_TEST Sources/*.swift Tests/LiveProbe.swift -o "$testApp/Contents/MacOS/InkyPaw"
    codesign --force --sign - --timestamp=none "$testApp"
    "$testApp/Contents/MacOS/InkyPaw" | tee build/live.log
    grep -Fq "failures []" build/live.log
else
    swiftc $flags ${files:#Sources/main.swift} Tests/Checks.swift -o build/checks
    build/checks
    swiftc $flags $rig Tests/BehaviorCheck.swift -o build/behavior
    build/behavior
    swiftc $flags $toy Tests/WoolCheck.swift -o build/wool
    build/wool --preview
    swiftc $flags $toy Tests/PawContact.swift -o build/paw-contact
    build/paw-contact
fi
