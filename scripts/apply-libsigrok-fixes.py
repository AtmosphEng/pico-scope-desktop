import argparse
import subprocess
from pathlib import Path


def apply_fixes(source, check_only=False):
    relative = "src/hardware/raspberrypi-pico/protocol.c"
    original = subprocess.check_output(
        ["git", "-c", "core.autocrlf=true", "-C", str(source),
         "show", f"HEAD:{relative}"]
    )
    old = (
        b"while ((num_read = serial_read_blocking(serial, buf, 2, 10)))\n"
        b'\t\tsr_dbg("swack drops 2 bytes %d %d", buf[0], buf[1]);\n\n'
        b"\tsend_serial_str(serial, str);"
    )
    new = (
        b"while ((num_read = serial_read_blocking(serial, buf, 2, 10)) > 0)\n"
        b'\t\tsr_dbg("swack drops 2 bytes %d %d", buf[0], buf[1]);\n\n'
        b"\tif (num_read < 0) {\n"
        b'\t\tsr_err("Serial drain failed (%d).", num_read);\n'
        b"\t\treturn SR_ERR;\n\t}\n\n"
        b"\tif (send_serial_str(serial, str) != SR_OK)\n"
        b"\t\treturn SR_ERR;"
    )
    if original.count(old) != 1:
        raise SystemExit("libsigrok: expected ACK helper does not match pinned source")
    expected = original.replace(old, new)
    path = source / relative
    actual = path.read_bytes().replace(b"\r\n", b"\n")
    changed = subprocess.check_output(
        ["git", "-c", "core.autocrlf=true", "-C", str(source),
         "diff", "--name-only", "HEAD"], text=True
    ).splitlines()
    if any(name != relative for name in changed):
        raise SystemExit("libsigrok: unexpected changes outside managed ACK helper")
    if actual not in (original, expected):
        raise SystemExit("libsigrok: unexpected changes in managed ACK helper")
    if actual == original:
        if check_only:
            raise SystemExit("libsigrok: managed ACK correction is missing")
        path.write_bytes(expected)
        print("Applied desktop Pico ACK serial-error fix")
    else:
        print("Verified existing desktop Pico ACK serial-error fix")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true",
                        help="Verify the exact managed correction without modifying source")
    args = parser.parse_args()
    apply_fixes(Path(__file__).resolve().parent.parent / "build/sources/libsigrok",
                check_only=args.check)
