from pathlib import Path
import runpy
import subprocess
import os
import re

host = Path("packages/TelegramHost")
build = runpy.run_path(str(host / "build.py"))
env = {**os.environ, **build["variables"](Path("../telegram-engine").resolve())}
name = "testPassiveAttachmentKindsPaintInTheStockPreviewRoot"
case = "ChatHistoryMediaModeTests/" + name
file = Path("packages/ChatUI/Sources/ChatUI/ChatHistoryListBindings.swift")
base = file.read_bytes()
needle = b"images?.image(name) ?? ChatLoomDrawnGeneratedImages.image(name) ?? fallback?(name)"
assert base.count(needle) == 1

def test(broken):
    cmd = ["swift", "test", "--package-path", "packages/ChatUI", "--jobs", "3",
           "--manifest-cache", "none", "--filter", case]
    proc = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(proc.stdout[-3000:],flush=True)
    if broken:
        assert proc.returncode and re.search("ChatLoomAttachmentPreviewTests.swift:131(?::[0-9]+)?: error: .*" + name + ".*XCTAssertEqual failed",proc.stdout)
        assert "Executed 1 test, with" in proc.stdout
    else:
        assert proc.returncode == 0 and name in proc.stdout and "Executed 1 test, with 0 failures" in proc.stdout

test(False)
try:
    file.write_bytes(base.replace(needle,b"images?.image(name) ?? fallback?(name)"))
    test(True)
finally:
    file.write_bytes(base)
test(False)
subprocess.run(["git","diff","--exit-code","--",str(file)],check=True)
