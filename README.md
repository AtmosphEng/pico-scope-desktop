# Pico Scope Desktop

Integration project for a dual-channel Pico oscilloscope and logic analyser
using sigrok-pico firmware and the C++/Qt PulseView desktop application.

## Targets and scope

- Windows x64.
- Debian 12 i386, with a lightweight desktop, on an Asus Eee PC 1000H,
  deferred until the Windows version is complete.
- Required: dual-channel analog acquisition and logic analysis.
- Optional: external triggering, only if it does not delay core functionality.
- Windows 32-bit is out of scope.
- User-confirmed board: Raspberry Pi Pico (RP2040), connected by USB with no
  signal wires. Approved baseline UF2 flashed; post-flash identification passed.

Compatibility, practical analog bandwidth, sustained acquisition performance,
and hardware reliability have not yet been validated. Debian 12 i386 LTS is
scheduled through 30 June 2028, with package-specific coverage limitations.

## Repositories and pinned source

| Component | Fork | Upstream | Initial pinned commit |
| --- | --- | --- | --- |
| Firmware | [AtmosphEng/sigrok-pico](https://github.com/AtmosphEng/sigrok-pico) | [pico-coder/sigrok-pico](https://github.com/pico-coder/sigrok-pico) | `9b7d1442be236d38c87959eb1475ce17a6e2cdd9` |
| Desktop | [AtmosphEng/pulseview](https://github.com/AtmosphEng/pulseview) | [sigrokproject/pulseview](https://github.com/sigrokproject/pulseview) | `af02198741b4e57c9f9b796bd5e6c0f2ae9f2f2b` |

The submodules pin source revisions, not verified releases. Neither component
has been modified. A compatible libsigrok build containing the Pico driver is
also required; its revision and dependencies are pinned in
[dependencies.json](dependencies.json).
Do not assume the older stable PulseView binary bundle supports sigrok-pico.

## Clone and remotes

```sh
git clone --recurse-submodules https://github.com/AtmosphEng/pico-scope-desktop.git
cd pico-scope-desktop
git -C firmware remote add upstream https://github.com/pico-coder/sigrok-pico.git
git -C pulseview remote add upstream https://github.com/sigrokproject/pulseview.git
```

For an existing clone, initialize the pinned submodules with:

```sh
git submodule update --init --recursive
```

Submodule URLs and commits are versioned; local `upstream` remote settings are
not. Add those remotes only if they are absent. `origin` points to the
AtmosphEng fork, and `upstream` points to the original project.

## Tracked setup steps

1. **step1:** Repository names approved.
2. **step2:** Public visibility approved for all three repositories.
3. **step3:** Local root approved:
   `D:\SBOX\WORK\aaaPROJ\projects\pico-scope-desktop`.
4. **step4:** GitHub repositories created; local clone and pinned submodules
   configured. Approved initial integration commit `582fc6f` published.
5. **step5:** Windows foundation only: source build, runtime, available upstream
   tests, accepted GUI/demo and Pico identification, and current D10 generator
   build evidence. Physical acquisition and Linux are not gates for this step.

### Approved 30-minute Windows milestones

Scope version: `windows-30-minute-milestones-v2`. Each milestone has a maximum
30-minute active-work budget; report a blocker at the limit rather than expanding
its scope. Expected step5 closeout is 10-15 minutes; steps6-10 are 20-30 minutes
each when hardware and approvals are ready.

| Step | Scope |
| --- | --- |
| step6 | Fresh XIAO identification, separate upload approval and D10 generator upload |
| step7 | Safe waveform/wiring checks and first real A0 analog capture |
| step8 | Simultaneous A0/A1 capture and basic independent-channel checks |
| step9 | Known digital capture and basic host-side triggering |
| step10 | Short repeat-capture/reconnect smoke test with memory observations |

step10 is not the final project step or long-term stability certification.
Decoding, extended reliability, bandwidth, deployment and repository checkpoints
remain later Windows work. Debian/Eee PC testing follows Windows completion.

### Narrowed step5 closeout: 2026-12-29

**GO:** fresh test5 passed under `windows-30-minute-milestones-v2`.
Windows runtime/source checks, previously accepted GUI/demo and Pico
identification, and current hash-backed D10 generator build evidence passed.
The available upstream Windows suite again passed 11 cases and 31,457,521
assertions. All 13 focused runner regression cases passed.

test6-test10 were also run and each correctly reported **NO-GO** for its pending
manual hardware acceptance, with its own persisted scope-versioned report.
Old timestamped broad-scope test5 NO-GO reports were not modified.
No XIAO upload, new hardware access, commit or push occurred during this closeout.

The subsequent saved checkpoint is documented in
[milestones/steptest5/README.md](milestones/steptest5/README.md). It includes
source-built desktop binaries and immutable test snapshots; the separate
generator repository is private and retains its own source and firmware.
This checkpoint does not include or certify a standalone runtime distribution.

## Numbered GO/NO-GO test suite

Ask the assistant **"run test5"** (or test1 through test10) to rerun the
corresponding checks and report the current results. Run directly from
Windows PowerShell with:

```powershell
.\scripts\test.ps1 -Step 5
```

If local script execution is disabled, the approved process-only invocation
on this Windows machine is:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\test.ps1 -Step 5
```

This does not change persistent execution policy. Do not override a managed
policy or bypass a security refusal; obtain approval for any policy change.

| Test | Step | Required checks |
| --- | --- | --- |
| test1 | step1 | Approved GitHub repository names and public API existence |
| test2 | step2 | Public visibility, correct fork parents and independent integration repository |
| test3 | step3 | Approved local root and repository/submodule layout |
| test4 | step4 | Fork/upstream remotes, committed submodule pins, unchanged tracked submodule source and published main matching local HEAD |
| test5 | step5 | Windows executable architecture, source pins/integrity, built/staged runtime discovery, upstream tests, accepted GUI/demo/Pico identification and hash-current D10 generator build |
| test6 | step6 | Accepted XIAO identification/upload evidence |
| test7 | step7 | Accepted safe setup and first A0 acquisition evidence |
| test8 | step8 | Accepted simultaneous A0/A1 and basic independent-channel evidence |
| test9 | step9 | Accepted digital capture and host-side trigger evidence |
| test10 | step10 | Accepted short repeat/reconnect/memory-observation smoke evidence |

Each run saves a timestamped JSON report and, for test5, fresh process logs
under ignored `build\test-results\testN`. The most recent report is
`build\test-results\testN\latest.json`. Reports contain individual GO/NO-GO
results, reasons, timestamps and the integration commit. Exit code 0 means
GO; exit code 1 means NO-GO. A prerequisite that is unavailable or a
required check that is pending is NO-GO, not a successful skip.
Unexpected runner errors terminate with a PowerShell error and must not
be interpreted as GO or as a fresh completed report.

New test5-test10 reports identify their scope version, milestone and deferred
records. Historical timestamped test5 NO-GO reports retain the old, broader
acceptance scope unchanged. A narrowed test5 GO does not pass their unperformed
hardware/Linux requirements.

Tests do not install, rebuild, clean, update, flash, commit or push anything.
test1/test2 query the unauthenticated public GitHub API; test4 reads the
remote main ref. Network errors and API rate limits prevent GO for those
checks. test4 validates committed setup, not uncommitted step5 work.

test6-test10 only check their own manual acceptance records; running them never
identifies, flashes or captures from a device. Pending records produce NO-GO.

test5 runs the existing native executables with the dedicated UCRT64 runtime
on PATH and Qt in offscreen mode. It does not open a serial port or validate
visible rendering automatically. The staged-runtime check removes UCRT64 bin
from PATH, verifies the staged executable matches the build, and checks
driver/decoder discovery. Its separate `windowsSoftwareResult` can be GO while
overall test5 remains NO-GO. Existing available upstream Windows tests do
not include the disabled analog/logic segment suites or prove acquisition.
Process execution is bounded to 120 seconds per executable.

test5 also reads the separate generator's `build\latest-build.json`, requiring a
successful dated build for `xiao_samd21` / `seeed_xiao` and matching hashes for
all current source inputs, build helper/configuration and ELF/BIN artifacts.
Missing, changed, added or duplicated files invalidate the evidence. Produce
fresh evidence with that project's `scripts\build.ps1`; test5 does not rebuild.
Runner acceptance/invalidation regression tests require no extra dependencies:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tests\runner.tests.ps1
```

[tests/acceptance.json](tests/acceptance.json) tracks the required manual or
external checks. Windows GUI/demo and Pico firmware identification have been
accepted; step6-step10 and legacy acquisition/recovery/Debian checks are pending.
Only the records mapped to the selected milestone are gates. Only mark a record `accepted` after
the user accepts actual test evidence; record an ISO-8601 `acceptedAt` and
an `evidence` description/reference containing the tested source/binary
versions, setup, procedure, measured results and limitations. This is a
human acceptance record, not independently verified hardware evidence.
Revert affected records to `pending` when source, binaries, board or setup
changes invalidate them. Missing records or undated/empty evidence cannot
produce overall GO. Keep secrets and private machine details out of this
public checklist; detailed transient logs may remain under ignored build.
The GUI/demo acceptance also records `executableSha256`; test5 requires it
to match the staged executable, so replacing that binary invalidates the
old GUI acceptance.

Full-project hardware acceptance, beyond these foundation/smoke milestones,
will cover safely conditioned dual-channel signals, logic capture/representative
decoding and measured practical bandwidth. Recovery, memory and Eee PC
responsiveness need measured evidence with acceptance criteria agreed before
those physical tests. Optional hardware external triggering does not block
these milestones. Debian checks are postponed until Windows completion; physical checks remain
pending until their approved test setup is available. No flash is approved by
running this suite.

## Compatibility preflight: 2026-12-29

- The pinned PulseView source supports Qt 5 (minimum 5.3) or Qt 6 (minimum
  6.2), and C++11 or newer. Required libraries include GLib, glibmm,
  libsigrok with C++ bindings, and Boost filesystem/serialization.
  Protocol decoding additionally requires libsigrokdecode.
- Debian 12 packages PulseView 0.4.2-3 and libsigrok 0.5.2-4. Do not rely on
  these packages alone for Pico support. Select a newer libsigrok revision
  containing the `raspberrypi-pico` driver and build the pinned frontend
  against compatible libraries.
- Current upstream libsigrok driver source expects protocol version `02`.
  The pinned firmware source emits `SRPICO,A%02d1D%02d,02`, so the identification
  format agrees at source level. This is not a hardware/protocol test or a
  verification of the checked-in UF2 binaries.
- The firmware checkout includes RP2040 and RP2350 UF2 variants. Its CMake
  configuration defaults to `pico`, SDK 2.1.0, Arm toolchain `13_3_Rel1`,
  and picotool 2.1.0. Confirm the user's actual board before selecting a binary
  or building/flashing firmware.
- Windows user settings select
  `C:\Program Files\CMake\bin\cmake.exe`, verified as 4.4.4.
  The installed Qt kit is `D:\Qt\6.8.3\msvc2022_64`, verified as Qt 6.8.3
  with `win32-msvc`. Visual Studio 2022 Build Tools provides x64 MSVC
  19.44.35229. No project-specific compiler kit has been selected.
- MSYS2, the Pico SDK directory, and required pkg-config/Autotools commands
  were not found in the checked locations or on PATH. The existing MSVC Qt
  kit must not be mixed with MinGW libraries. A coherent Windows build
  environment and dependency versions still need to be selected.
- WSL is not installed; no Debian build environment or remote machine has
  been configured for this project. Debian i386 compatibility and Eee PC
  performance remain unverified.

The initial inspection did not build or install dependencies. The user then
approved a dedicated MSYS2 environment; see the Windows build progress below.
No serial access or flash had been performed at that initial inspection.
The approved narrowed step5 now assesses Windows foundation only; acquisition
and deferred target validation require their own later milestones.

Sources: pinned component CMake files and firmware identification code;
[upstream Pico driver](https://github.com/sigrokproject/libsigrok/blob/master/src/hardware/raspberrypi-pico/api.c);
[Debian PulseView package](https://packages.debian.org/bookworm/pulseview);
[Debian libsigrok package](https://packages.debian.org/bookworm/libsigrok-dev);
[sigrok build requirements](https://sigrok.org/wiki/Building).

## Windows source-build progress

The approved dedicated environment is `C:\msys64`, MSYS2 UCRT64. Its dated
2026-12-16 base archive was verified against the SHA-256 recorded in
[dependencies.json](dependencies.json) before extraction. Existing
`D:\Qt\6.8.3\msvc2022_64` and Visual Studio installations were not changed.

Installed tools include GCC 16.2.0, CMake 4.5.2, Ninja 1.13.2, Qt 5.15.19,
Boost 1.93.0 and Python 3.14.11. Key package versions and source revisions are
recorded in the dependency manifest. MSYS2 is a rolling distribution: those
versions describe this environment, not a guarantee that future installations
will resolve to the same packages.

Unmodified libsigrok and libsigrokdecode sources have built and installed into
this dedicated environment. libsigrok was configured with C++ bindings and the
Pico and demo drivers. PulseView `0.5.0-git-af02198` built successfully as a
native x64 executable, with decoding and its existing tests enabled.

Runtime verification with `--version` exited successfully and listed the
`raspberrypi-pico` driver and protocol decoders. The available upstream Windows
test executable passed all 11 cases (31,457,521 assertions). The analog and
logic-segment suites are not enabled in this upstream Windows test build;
attempting those selectors returned no matching tests. These results do not
validate actual Pico acquisition, GUI rendering, or Eee PC performance.

The Windows manual-images symlink could not be created without an additional
privilege. Upstream CMake treats this as a manual-rendering warning and
continued configuration. Do not elevate permissions merely to remove it.
An upstream warning about a null context in command-line log-level handling
was also observed; its runtime behaviour has not been investigated.
Headless Qt verification emitted font warnings; visible GUI rendering and
standalone deployment were not covered by that initial headless test.

Two integration-runner issues were corrected without changing upstream source:
editing the shell script during its first execution caused a trailing command
error after both executables linked, and the subsequent pin check initially
used a Git environment with different CRLF handling. The script now reports
missing tools explicitly, uses consistent Git line-ending handling, and passed
a complete incremental rerun. Do not edit a build script while it is executing.

Dependency checkouts are stored in ignored `build\sources` directories and
must match the commits in [dependencies.json](dependencies.json).
[scripts/build-windows.sh](scripts/build-windows.sh) builds incrementally
without cleaning and stops on errors. Run it from a UCRT64 login shell:

```sh
bash scripts/build-windows.sh libsigrok
bash scripts/build-windows.sh libsigrokdecode
bash scripts/build-windows.sh pulseview
```

The approved toolchain packages must already be present. The script clones
missing dependency sources at the manifest pins and rejects mismatched or
tracked-modified existing checkouts rather than resetting them.
It does not install packages, update existing source, flash hardware or
create a standalone distribution. Logs for the dependency builds are in
`build/logs`. The frontend output is in `build/windows-pulseview`.

Debian/Eee PC testing is postponed until the Windows version is complete.

### Visible Windows GUI/demo validation: 2026-12-29

The user approved local runtime staging and visible testing with the built-in
**Demo device**, without scanning or connecting real hardware.
[scripts/stage-windows-runtime.ps1](scripts/stage-windows-runtime.ps1) copies
the existing executable, Qt plugins, recursively resolved UCRT64 DLL imports,
Python standard library/native modules and installed decoder data into ignored
`build\windows-gui`, and records file hashes in `runtime-manifest.json`.
It does not install, update or modify upstream source or the installed runtime.
Run using the approved process-only script policy:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\stage-windows-runtime.ps1
```

Initial staging exposed two deployment prerequisites: this Qt installation
does not supply ANGLE `libGLESv2.dll`, and relocating libpython without its
standard library prevents initialization. The staging script disables
unavailable optional ANGLE deployment and copies the required Python runtime
data. It also includes the offscreen plugin for automated version checks.
The first visible launch failed with a Windows-recorded Qt5Core initialization
crash; corrected staging subsequently passed its version check and visible
startup. These deployment issues were resolved without rebuilding or changing
third-party source.

Observed and user-accepted: a visible PulseView window, completed finite
capture with the displayed **1 M samples** limit, A0-A4 analog demo waveforms,
D0-D7 digital demo traces, zoom and vertical scrolling. The test window was
closed and generated unsaved demo data discarded with approval. Native GUI
fonts rendered; offscreen checks still emit font-directory warnings.

This is a development GUI-test runtime, not a published standalone package.
Fresh-machine deployment, licence/source packaging, physical Pico acquisition,
representative protocol decoding, memory bounds, reconnect recovery and
Debian/Eee PC usability remain unverified. Firmware flashing was subsequently
approved separately, as described below; further flashes require new approval.

### RP2040 hardware preparation: 2026-12-29

Approved passive Windows metadata identified a healthy Pico USB CDC device.
One separately approved, bounded query using the upstream driver settings and
`*` followed by `i\n` returned binary data rather than the required
`SRPICO,AxxyDzz,02` response. The serial port was closed and no capture started.
The initial `windows-pico-identification` was therefore NO-GO; physical
acquisition remained unperformed, not failed. Local port/response evidence is retained in ignored
`build\logs\pico-identification.json`, not as a permanent public port mapping.
Recheck the actual device/port before each future serial-access approval.

The user confirms this Pico is dedicated to the project and permits replacing
its unidentified existing contents without a backup. Firmware-transition
preparation was approved, followed by separate explicit flashing approval tied
to the confirmed BOOTSEL drive.
[pico_rel3_baseline.uf2](firmware/pico_sdk_sigrok/release/pico_rel3_baseline.uf2)
was verified as a 139,264-byte, 272-block UF2 with RP2040 family ID `E48BFF56`.
Its SHA256 is
`D1F6BC499DF44CDB5F2F33587D5BEA4CD7186D6EAB7C15DF0E53568C569847BB`.
This verifies the shipped candidate's structure and integrity, not a
source-reproduced firmware build or runtime acquisition.

After verifying the sole `RPI-RP2` BOOTSEL drive and its `Raspberry Pi RP2`
board information, the approved UF2 was written once. The Pico rebooted and
re-enumerated; one approved post-flash query returned `SRPICO,A031D21,02`,
matching the pinned driver with three analog and 21 digital channels.
The user accepted identification GO. The serial port was closed, and no
acquisition or signal wiring has occurred. Flash and post-flash evidence is
in ignored `build\logs\pico-flash.json` and
`build\logs\pico-identification-postflash.json`. The prior incompatible
identification evidence has been retained. Do not reuse the old port mapping.

The next requested test setup is an external original Seeeduino XIAO SAMD21
on its expansion board. The user approved a separate PlatformIO/C++ project
at `D:\SBOX\WORK\aaaPROJ\projects\xiao_samd21_waveform_generator`.
Its nominal 1 kHz/50% **D10 (PA06)** square-wave firmware built successfully with the
existing IDE-bundled PlatformIO 6.2.0, Atmel SAM 8.3.0, Seeed core 1.8.5 and
GNU Arm 7.2.1; the revised D10 incremental build took 1.93 seconds.
No XIAO upload or physical signal verification has occurred.
The user selected **D10 (PA06)** as output; remove any microSD card before
testing, since that pin is also SPI MOSI on the expansion board.
Pico firmware and upstream source remain unchanged by the generator work.

A same-Pico generator was considered but not approved. The unchanged baseline
reserves GP0/GP1 for debug UART; GP1 RX is unused.
The upstream full-pin `PIN_TEST_MODE` is not a suitable substitute: it turns
acquisition inputs into outputs and risks output contention. A single-pin
generator needs an agreed implementation, verified firmware build toolchain,
safe jumper setup and separate approval before any modified image is flashed.

Some upstream getting-started text is stale: the top-level README links to
an absent `GettingStarted.md`, and USER_GUIDE refers to an older identification
version and a driver name with underscores. Use the checked source protocol
version and actual displayed UI names rather than those examples. Upstream
files have not been changed.

## Verification plan

Before building, verify the selected CLI, exact executable, compiler/toolchain,
SDK and dependency versions for the active target. Preserve incremental build
state; do not clean or update dependencies without an agreed reason.

First verify driver compatibility and build reproducibility, then test:

- Two analog channels capturing known, safely conditioned signals.
- Logic acquisition and representative protocol decoding.
- Disconnect/reconnect recovery and bounded memory usage.
- Responsiveness at the Eee PC's 1024x600 display resolution after Windows completion.
- Capture reliability and measured practical bandwidth.

External triggering is optional. No hardware trigger capability is promised.
Pico inputs require appropriate protection and must not receive voltages
outside their permitted range. Confirm the current device/port mapping before
serial access or flashing; flashing requires separate approval.

## Licences and publication

The upstream firmware and desktop projects carry GPL licences; retain their
licence files, copyright notices and corresponding-source obligations when
distributing binaries. This repository does not replace their licences.
Upstream-source modifications require explicit agreement.

Keep credentials, private machine configuration, build output and transient
logs out of these public repositories. Do not commit or push unrelated changes.
