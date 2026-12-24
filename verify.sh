set -euo pipefail
export LOOM_PORTABLE=1
swift --version
flags=(--package-path packages/FoundationUtils --triple arm64-apple-macosx11.0)
if [[ "$RUNNER_OS" == Windows ]]; then
  flags+=(-Xcxx -D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH)
fi
function run_tests() {
  swift test "${flags[@]}" --parallel --num-workers 1 --xunit-output "$PWD/$1.xml"
}
if [[ "$RUNNER_OS" == Windows && "$SWIFT" == 6.2.3 ]]; then
  if run_tests before > before.log 2>&1; then
    echo "Expected the original type checker failure on 6.2.3"
    exit 1
  fi
  grep -m1 'QRCodeEncoderTests.swift:65:16: error: the compiler is unable to type-check this expression' before.log
fi
if swift build --package-path packages/FoundationUtils > original.log 2>&1; then
  echo "Unexpected baseline success"; exit 1
fi
grep -m1 "FileDownload.swift.*error:.*value(forHTTPHeaderField:).*10.15" original.log
run_tests base
python3 ../apply.py
git diff --check
git diff --stat
swift build "${flags[@]}"
run_tests after
python3 - <<'PY'
import xml.etree.ElementTree as ET
cases=ET.parse("after.xml").findall(".//testcase")
qr=[t for t in cases if "QRCodeEncoderTests" in str(t.attrib)]
print("Executed",len(cases),"tests, including",len(qr),"QR tests")
assert len(cases)>len(qr)>=6
assert all(t.find("failure") is None and t.find("error") is None and t.find("skipped") is None for t in qr)
assert any("testCodesThatCoreImageMeasuredAndRead" in str(t.attrib) for t in qr)
PY
