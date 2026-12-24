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
swift test "${flags[@]}" --filter PlatformWindowsTests --parallel --num-workers 1 --xunit-output "$PWD/baseline.xml"
git apply --check ../WindowsMemoryPressureTests.swift.patch
git apply ../WindowsMemoryPressureTests.swift.patch
if swift test "${flags[@]}" --filter WindowsMemoryPressureTests.testAnImpossibleCommitLimitIsIgnored > red.log 2>&1; then
  echo "Regression did not fail"; exit 1
fi
grep -m1 'WindowsMemoryPressureTests.swift:65:.*XCTAssertEqual failed' red.log
git apply --check ../WindowsMemoryPressure.swift.patch
git apply ../WindowsMemoryPressure.swift.patch
git diff --check
git diff --stat
python3 - <<'PY'
from pathlib import Path
import hashlib
for f, expected in {
 "Sources/PlatformWindows/WindowsMemoryPressure.swift":"ff478033bdf4bd0c5efadc3737b0364e6ba3cff238d1a6de5e802825fa30ad24",
 "Tests/PlatformWindowsTests/WindowsMemoryPressureTests.swift":"d804f5d883347f39af3332957e9ed37bb347e3827474d28c1e70cdd5cd3cf2dd"
}.items():
    assert hashlib.sha256((Path('packages/PlatformServices')/f).read_text(encoding="utf-8").encode()).hexdigest() == expected
PY
swift test "${flags[@]}" --filter WindowsMemoryPressureTests
swift test "${flags[@]}" --filter PlatformWindowsTests --parallel --num-workers 1 --xunit-output "$PWD/windows.xml"
python3 - <<'PY'
import xml.etree.ElementTree as ET
cases=ET.parse("windows.xml").findall(".//testcase")
focus=[t for t in cases if "WindowsMemoryPressureTests" in str(t.attrib)]
from collections import Counter
base=ET.parse("baseline.xml").findall(".//testcase")
def inventory(entries):
    return Counter((t.get('classname'),t.get('name'),t.find('skipped') is not None) for t in entries)
assert inventory(cases)==inventory(base), (inventory(base)-inventory(cases), inventory(cases)-inventory(base))
assert len(cases)==len(base) and len(focus)==5
print("Matched the complete test inventory and skip status:",len(base),"cases")
assert all(t.find("failure") is None and t.find("error") is None and t.find("skipped") is None for t in focus)
assert any("testAnImpossibleCommitLimitIsIgnored" in str(t.attrib) for t in focus)
print("Executed",len(cases),"tests, including",len(focus),"memory pressure tests")
PY
