import argparse
import subprocess
from pathlib import Path


SCALE_GUARD = b"""
\t\t/* Preserve one-byte legacy behavior; wider samples must not guess scaling. */
\t\tif (devc->a_size > 1) {
\t\t\tgboolean valid = num_tokens == 2;
\t\t\tif (valid) {
\t\t\t\tgchar *scale_end, *offset_end;
\t\t\t\tgint64 scale = g_ascii_strtoll(tokens[0], &scale_end, 10);
\t\t\t\tgint64 offset = g_ascii_strtoll(tokens[1], &offset_end, 10);
\t\t\t\tvalid = scale > 0 && scale <= G_MAXINT32 && !*scale_end &&
\t\t\t\t\toffset >= G_MININT32 && offset <= G_MAXINT32 &&
\t\t\t\t\toffset_end != tokens[1] && !*offset_end;
\t\t\t}
\t\t\tif (!valid) {
\t\t\t\tsr_err("Invalid multi-byte analog scale for A%d: %s", i, response);
\t\t\t\tg_strfreev(tokens);
\t\t\t\tg_free(cmd);
\t\t\t\treturn SR_ERR;
\t\t\t}
\t\t}
"""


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
    legacy = original.replace(old, new)
    scale_anchor = b"\t\tnum_tokens = g_strv_length(tokens);\n"
    if legacy.count(scale_anchor) != 1:
        raise SystemExit("libsigrok: expected analogue metadata parser does not match pinned source")
    expected = legacy.replace(scale_anchor, scale_anchor + SCALE_GUARD)
    path = source / relative
    actual = path.read_bytes().replace(b"\r\n", b"\n")
    changed = subprocess.check_output(
        ["git", "-c", "core.autocrlf=true", "-C", str(source),
         "diff", "--name-only", "HEAD"], text=True
    ).splitlines()
    if any(name != relative for name in changed):
        raise SystemExit("libsigrok: unexpected changes outside managed Pico corrections")
    if actual not in (original, legacy, expected):
        raise SystemExit("libsigrok: unexpected changes in managed Pico corrections")
    if actual != expected:
        if check_only:
            if actual == original:
                raise SystemExit("libsigrok: managed ACK correction is missing")
            raise SystemExit("libsigrok: managed multi-byte analogue metadata correction is missing")
        path.write_bytes(expected)
        print("Applied desktop Pico ACK and multi-byte analogue metadata fixes")
    else:
        print("Verified existing desktop Pico ACK and multi-byte analogue metadata fixes")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true",
                        help="Verify the exact managed correction without modifying source")
    args = parser.parse_args()
    apply_fixes(Path(__file__).resolve().parent.parent / "build/sources/libsigrok",
                check_only=args.check)
