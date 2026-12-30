#!/usr/bin/env bash
set -euo pipefail

if [[ ${MSYSTEM:-} != UCRT64 ]]; then
    echo "Run this script in the dedicated MSYS2 UCRT64 environment." >&2
    exit 1
fi

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
mkdir -p build/logs

for tool in git python gcc g++ cmake ninja pkg-config qmake-qt5 autoreconf make; do
    if ! command -v "$tool"; then
        echo "Missing required UCRT64 build tool: $tool" >&2
        exit 1
    fi
done
gcc -dumpmachine
gcc --version | head -n 1
cmake --version | head -n 1
qmake-qt5 -query QT_VERSION
pkg-config --modversion glib-2.0 glibmm-2.4 libzip libserialport

python - <<'PY'
import json
import pathlib
import subprocess
import runpy

manifest = json.loads(pathlib.Path("dependencies.json").read_text())
for name in ("libsigrok", "libsigrokdecode"):
    dependency = manifest[name]
    path = pathlib.Path("build/sources") / name
    if not path.exists():
        subprocess.run(["git", "-c", "core.autocrlf=true", "clone",
                        dependency["repository"], str(path)], check=True)
        subprocess.run(["git", "-c", "core.autocrlf=true", "-C", str(path), "checkout", "--detach",
                        dependency["commit"]], check=True)
    actual = subprocess.check_output(
        ["git", "-C", str(path), "rev-parse", "HEAD"], text=True).strip()
    if actual != dependency["commit"]:
        raise SystemExit(f"{name}: source revision differs from dependencies.json")
    if name == "libsigrok":
        runpy.run_path("scripts/apply-libsigrok-fixes.py")["apply_fixes"](path)
    else:
        subprocess.run(["git", "-c", "core.autocrlf=true", "-C", str(path),
                        "diff", "--quiet", "HEAD"], check=True)
PY

stage=${1:-all}
case "$stage" in
    libsigrok|libsigrokdecode|pulseview|all) ;;
    *) echo "Unknown build stage: $stage" >&2; exit 1 ;;
esac

if [[ $stage == libsigrok || $stage == all ]]; then
    (
        cd build/sources/libsigrok
        [[ -f configure ]] || ./autogen.sh
        if [[ ! -f Makefile ]]; then
            ./configure --host=x86_64-w64-mingw32 --prefix=/ucrt64 \
                --disable-all-drivers --enable-raspberrypi-pico --enable-demo \
                --enable-cxx --disable-python --disable-ruby --disable-java
        fi
        make -j2
        make install
    ) >build/logs/libsigrok.log 2>&1 || {
        tail -n 60 build/logs/libsigrok.log >&2
        exit 1
    }
    pkg-config --modversion libsigrok libsigrokcxx
fi

if [[ $stage == libsigrokdecode || $stage == all ]]; then
    (
        cd build/sources/libsigrokdecode
        [[ -f configure ]] || ./autogen.sh
        if [[ ! -f Makefile ]]; then
            ./configure --host=x86_64-w64-mingw32 --prefix=/ucrt64
        fi
        make -j2
        make install
    ) >build/logs/libsigrokdecode.log 2>&1 || {
        tail -n 60 build/logs/libsigrokdecode.log >&2
        exit 1
    }
    pkg-config --modversion libsigrokdecode
fi

if [[ $stage == pulseview || $stage == all ]]; then
    pkg-config --modversion libsigrok libsigrokcxx libsigrokdecode
    cmake -S "$(cygpath -m "$root/pulseview")" \
        -B "$(cygpath -m "$root/build/windows-pulseview")" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_COMPILER=C:/msys64/ucrt64/bin/gcc.exe \
        -DCMAKE_CXX_COMPILER=C:/msys64/ucrt64/bin/g++.exe \
        -DCMAKE_PREFIX_PATH=C:/msys64/ucrt64 \
        -DSTATIC_PKGDEPS_LIBS=OFF -DENABLE_DECODE=ON -DENABLE_TESTS=ON
    cmake --build "$(cygpath -m "$root/build/windows-pulseview")" --parallel 2
fi
