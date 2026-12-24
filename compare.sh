set -euo pipefail
cd app
test "$(git rev-parse HEAD)" = 02527a0838f8239f0c261e438cb0be6973d32494
git diff --exit-code
test -s packages/SwiftMath/Sources/SwiftMath/Resources/latinmodern-math.otf
swift --version
if [ "$RUNNER_OS" = Windows ]; then
  RUNNER_TEMP="$(cygpath -u "$RUNNER_TEMP")"
fi
suite=DesktopTextEditorTests
regression=testCancellingMarkedReplacementRestoresTheDraftFormatting
control=testCommittingDifferentCodeUnitsKeepsAnUndoStep
run_suite() {
  swift test --package-path packages/PlatformServices --filter "$suite" > "$RUNNER_TEMP/$1.log" 2>&1 || { tail -75 "$RUNNER_TEMP/$1.log"; return 1; }
  tail -13 "$RUNNER_TEMP/$1.log"
  grep -E "Test Case .*testACancelledCompositionLeavesNoUndoStep.*passed" "$RUNNER_TEMP/$1.log"
}
result=0
full_suite() {
  local log="$RUNNER_TEMP/package-$1.log"
  echo "## Full package $1"
  swift test --package-path packages/PlatformServices > "$log" 2>&1 || { result=1; grep -Ei 'error:|failed|skipped:|fatal|crash|Signal [0-9]+|Issue recorded|✘' "$log" | head -38 || true; }
  grep -E "Test Suite '.*Tests' (passed|failed)|Executed [0-9]{3,} tests" "$log" | tail -14
  grep -E "Test Suite '.*PlatformFormulaFontsTests' passed" "$log"
  grep -E "Test Suite '.*DesktopTextEditorTests' passed" "$log"
  tail -12 "$log"
}
run_suite original
full_suite original
git apply --whitespace=error-all ../tests.patch
check_failure() {
  local scenario="$1"
  if run_suite "$scenario"; then echo 'Missing regression on clean source'; exit 1; fi
  grep -E "Test Case .*testACancelledCompositionBringsBackTheTextItReplaced.*failed" "$RUNNER_TEMP/$scenario.log"
}
check_failure negative
grep -E "Executed [0-9]+ tests?, with 1 failure" "$RUNNER_TEMP/negative.log"
git apply --whitespace=error-all ../control.patch
check_failure independent
grep -E "Test Case .*$regression.*failed" "$RUNNER_TEMP/independent.log"
grep -E "Test Case .*$control.*passed" "$RUNNER_TEMP/independent.log"
grep -E "Executed [0-9]+ tests?, with 2 failures" "$RUNNER_TEMP/independent.log"
git apply --whitespace=error-all ../fix.patch
git diff --check
run_suite controls
grep -E "Test Case .*$regression.*passed" "$RUNNER_TEMP/controls.log"
grep -E "Test Case .*$control.*passed" "$RUNNER_TEMP/controls.log"
git apply --reverse --whitespace=error-all ../control.patch
git diff --check
run_suite fixed
grep -E "Test Case .*testACancelledCompositionBringsBackTheTextItReplaced.*passed" "$RUNNER_TEMP/fixed.log"
full_suite candidate
exit "$result"
