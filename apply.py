from pathlib import Path
import hashlib

path = Path("packages/FoundationUtils/Tests/FoundationUtilsTests/QRCodeEncoderTests.swift")
original = path.read_text(encoding="utf-8")
data = original.encode("utf-8")
if hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest() != "cb0c78be3e826e867ea633e69e0e47efd4b9c6f0":
    raise ValueError("Unexpected QR test source")
lines = original.splitlines(keepends=True)
lines[64] = lines[64].replace("return [", "var samples = [", 1)
lines[65:68] = ['''        let doubled = (link + "/AbC123456789xyz").flatMap { [$0, $0] }
        for length in stride(from: 5, to: 600, by: 45) {
            samples.append(String(repeating: "0123456789", count: length / 10 + 1))
            samples.append(String(repeating: "HTTPS://T.ME/", count: length / 13 + 1))
            samples.append(String(doubled.prefix(length)))
        }
        return samples
''']
changed = "".join(lines).encode()
if hashlib.sha256(changed).hexdigest() != "8919cebaca4636a6b0511c0e21571712314ec9a9d390d036348a4df562613262":
    raise ValueError("Unexpected candidate")
path.write_bytes(changed)
