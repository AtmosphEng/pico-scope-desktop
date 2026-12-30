import importlib.util
import subprocess
import tempfile
from pathlib import Path
from unittest.mock import patch

root = Path(__file__).resolve().parent.parent
source = root / "build/sources/libsigrok/src/hardware/raspberrypi-pico/protocol.c"
spec = importlib.util.spec_from_file_location("libsigrok_fixes", root / "scripts/apply-libsigrok-fixes.py")
fixes = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fixes)
relative = "src/hardware/raspberrypi-pico/protocol.c"
original = subprocess.check_output(
    ["git", "-c", "core.autocrlf=true", "-C", str(root / "build/sources/libsigrok"),
     "show", f"HEAD:{relative}"]
)
for name, contents, missing in (
    ("read-only verification rejects missing correction", original, True),
    ("read-only verification accepts exact correction", source.read_bytes(), False),
):
    with tempfile.TemporaryDirectory(prefix="pico-fix-check-") as directory:
        fixture = Path(directory)
        protocol = fixture / relative
        protocol.parent.mkdir(parents=True)
        protocol.write_bytes(contents)
        changed = "" if missing else relative + "\n"
        with patch.object(fixes.subprocess, "check_output", side_effect=[original, changed]):
            try:
                fixes.apply_fixes(fixture, check_only=True)
            except SystemExit as error:
                if not missing or "managed ACK correction is missing" not in str(error):
                    raise
            else:
                if missing:
                    raise SystemExit(f"FAIL {name}: unexpectedly accepted pristine source")
        if protocol.read_bytes() != contents:
            raise SystemExit(f"FAIL {name}: verification modified source")
        print(f"PASS {name}")
text = source.read_text()
start = text.index("SR_PRIV int send_serial_w_ack(")
end = text.index("\n/* Process incoming data stream", start)
helper = text[start:end]
prefix = r"""
#include <stdio.h>
#include <stdlib.h>
#include <stddef.h>
#define SR_PRIV
#define SR_OK 0
#define SR_ERR -1
#define sr_dbg(...) ((void)0)
#define sr_err(...) fprintf(stderr, __VA_ARGS__)
struct sr_serial_dev_inst { int unused; };
static int scenario, reads, writes;
static int serial_read_blocking(struct sr_serial_dev_inst *serial,
    char *buf, size_t count, unsigned int timeout_ms)
{
    (void)serial; (void)count; (void)timeout_ms;
    if (++reads > 5)
        exit(42);
    if (scenario == 1)
        return -1;
    if (scenario == 2)
        return reads == 1 ? 2 : -1;
    if (scenario == 3 && reads == 1) {
        buf[0] = 'x'; buf[1] = 'y';
        return 2;
    }
    if ((scenario == 3 && reads == 2) ||
        (scenario == 4 && reads == 1))
        return 0;
    buf[0] = '*';
    return 1;
}
static int send_serial_str(struct sr_serial_dev_inst *serial, char *str)
{
    (void)serial; (void)str;
    ++writes;
    return scenario == 4 ? SR_ERR : SR_OK;
}
"""
suffix = r"""
int main(int argc, char **argv)
{
    struct sr_serial_dev_inst serial = {0};
    int result;
    if (argc != 2)
        return 99;
    scenario = atoi(argv[1]);
    result = send_serial_w_ack(&serial, "test\n");
    printf("%d %d %d\n", result, reads, writes);
    return 0;
}
"""
cases = (
    (1, "negative drain read", "-1 1 0"),
    (2, "data followed by drain error", "-1 2 0"),
    (3, "successful drain and ACK", "0 3 1"),
    (4, "command write failure", "-1 1 1"),
)
with tempfile.TemporaryDirectory(prefix="pico-ack-tests-") as directory:
    directory = Path(directory)
    c_path = directory / "pico-ack.c"
    exe_path = directory / "pico-ack.exe"
    c_path.write_text(prefix + helper + suffix)
    subprocess.run(
        ["gcc", "-Wall", "-Wextra", "-Werror", str(c_path), "-o", str(exe_path)],
        check=True, timeout=30,
    )
    for scenario, name, expected in cases:
        result = subprocess.run(
            [str(exe_path), str(scenario)], check=True, capture_output=True,
            text=True, timeout=3,
        )
        if result.stdout.strip() != expected:
            raise SystemExit(f"FAIL {name}: {result.stdout!r}, {result.stderr!r}")
        print(f"PASS {name}")
