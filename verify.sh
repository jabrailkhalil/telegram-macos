set -euo pipefail
export LOOM_PORTABLE=1
swift --version
flags=(--package-path packages/PlatformServices)
if [[ "$RUNNER_OS" == Windows ]]; then
  flags+=(-Xcxx -D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH)
elif [[ "$RUNNER_OS" == macOS ]]; then
  flags+=(--triple arm64-apple-macosx11.0)
fi
git rev-parse HEAD
swift build "${flags[@]}"
swift test "${flags[@]}" --filter WindowsMemoryPressureTests
git apply --check ../WindowsMemoryPressureTests.swift.patch
git apply ../WindowsMemoryPressureTests.swift.patch
if swift test "${flags[@]}" --filter WindowsMemoryPressureTests.testInvalidCommitReadingsDoNotEndAShortage > red.log 2>&1; then
  echo "Regression did not fail"; exit 1
fi
grep -m1 'WindowsMemoryPressureTests.swift:75:.*XCTAssertEqual failed' red.log
git apply --check ../WindowsMemoryPressure.swift.patch
git apply ../WindowsMemoryPressure.swift.patch
git diff --check
git diff --stat
python3 - <<'PY'
from pathlib import Path
import hashlib
for f, expected in {
 "Sources/PlatformWindows/WindowsMemoryPressure.swift":"3757c63f8797f1d33cdde12227f2fc92fb0e1db44afe7f130e2e2ea66aedf6f9",
 "Tests/PlatformWindowsTests/WindowsMemoryPressureTests.swift":"418c164501769bda3e57e596da912caa37f9a09f94c96938b1bff9ba5b0e5093"
}.items():
    assert hashlib.sha256((Path('packages/PlatformServices')/f).read_text(encoding="utf-8").encode()).hexdigest() == expected
PY
swift test "${flags[@]}" --filter WindowsMemoryPressureTests
swift test "${flags[@]}" --filter PlatformWindowsTests --parallel --num-workers 1 --xunit-output "$PWD/windows.xml"
python3 - <<'PY'
import xml.etree.ElementTree as ET
cases=ET.parse("windows.xml").findall(".//testcase")
focus=[t for t in cases if "WindowsMemoryPressureTests" in str(t.attrib)]
assert len(cases)>len(focus)>=6
assert all(t.find("failure") is None and t.find("error") is None and t.find("skipped") is None for t in focus)
assert any("testInvalidCommitReadingsDoNotEndAShortage" in str(t.attrib) for t in focus)
print("Executed",len(cases),"tests, including",len(focus),"memory pressure tests")
PY
