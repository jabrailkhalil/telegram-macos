set -euo pipefail
cd app
test "$(git rev-parse HEAD)" = 2f4b2e003b0563891367a7531fe57a2bb64a93bb
git diff --exit-code
swift --version
suite=WindowsH264EncoderTests
trigger=testInvalidationDuringWriteDropsTheFrameInsteadOfDeliveringIt
control=testAnInvalidatedEncoderDropsEveryWaitingFrameOnce
if [ "$RUNNER_OS" = Windows ]; then RUNNER_TEMP="$(cygpath -u "$RUNNER_TEMP")"; fi
run_suite() {
  local log="$RUNNER_TEMP/$1.log"
  swift test --package-path packages/PlatformServices --filter "$suite" > "$log" 2>&1 || { tail -50 "$log"; return 1; }
  tail -18 "$log"
  grep -E "Test Case .*$control.*passed" "$log"
}
run_suite original
git apply --whitespace=error-all ../negative.patch
if run_suite negative; then echo "Missing regression on clean code"; exit 1; fi
grep -E "Test Case .*$trigger.*failed" "$RUNNER_TEMP/negative.log"
grep -E "Test Case .*$control.*passed" "$RUNNER_TEMP/negative.log"
grep -E "Executed [0-9]+ tests?, with 1 failure" "$RUNNER_TEMP/negative.log"
git apply --whitespace=error-all ../fix.patch
git diff --check
run_suite fixed
grep -E "Test Case .*$trigger.*passed" "$RUNNER_TEMP/fixed.log"
swift test --package-path packages/PlatformServices > "$RUNNER_TEMP/package.log" 2>&1 || { tail -90 "$RUNNER_TEMP/package.log"; exit 1; }
tail -10 "$RUNNER_TEMP/package.log"
grep -E "Test Suite '.*WindowsH264EncoderTests' passed" "$RUNNER_TEMP/package.log"
