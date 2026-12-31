# Pico Scope Desktop

Integration project for a dual-channel Pico oscilloscope and logic analyser
using sigrok-pico firmware and the C++/Qt PulseView desktop application.

## 12bit checkpoint

The [12bit checkpoint](milestones/12bit/README.md) preserves the verified
dual-channel Windows bench, its firmware, measurements and known limits.

## 7bits checkpoint

The [7bits checkpoint](milestones/7bits/README.md) preserves the tested Windows
bench state, relevant binaries and capture evidence across the four project
repositories. Analogue acquisition remains limited to **7 bits** by the firmware;
accepting that limitation was the assistant's choice, not the user's.
See [lessons learned](lessons_learned.md). No 12-bit upgrade or dedicated hardware
trigger is included, and Windows distribution work is deferred.

## Guarded 12-bit upgrade: new step1

The firmware now has one compile-time `SIGROK_ADC_BITS` selection: **7** (legacy
default) or **12**. `SIGROK_PICO_MODE` retains the upstream digital32 default
(**2**); explicitly select baseline mode **0** for the three analogue inputs.
Invalid values fail configuration. The 12-bit path retains ADC FIFO bits,
uses 16-bit DMA/storage and sends each sample as two marked 7-bit payload bytes,
least-significant first. The existing libsigrok decoder supports that format.
Nominal scaling is 806 microvolts/code, not a calibration or 12-bit accuracy claim.
The immutable `7bits` checkpoint and historical hardware acceptance remain intact.

Step1 is **compile/host-regression validation only**. Both RP2040 baseline
variants use Pico SDK **2.1.0**, ARM GNU **13.3.Rel1** (GCC 13.3.1),
the IDE-selected `C:\msys64\ucrt64\bin\cmake.exe` (4.5.2) and Ninja (1.13.2).
Separate incremental build directories are `build\pico-7bit` and
`build\pico-12bit`. Configure the firmware source with the verified SDK/toolchain
paths, `PICO_BOARD=pico`, `PICO_PLATFORM=rp2040`, `SIGROK_PICO_MODE=0` and
the desired `SIGROK_ADC_BITS`. These compile-only builds use the SDK option
`PICO_NO_PICOTOOL=1`: ELF/BIN outputs, **no UF2**. A verified pinned picotool
was not yet verified at the end of step1; step2 below completes offline UF2
generation without the SDK's unpinned fallback.

After configuring the baseline firmware, run `python tests\pico-analog.tests.py`
with the verified existing native compiler, IDE-selected CMake and Ninja on PATH.
It compiles the actual firmware sender and existing libsigrok
decoder, exercising all ADC codes, two/three-channel ordering, USB-buffer flush
boundaries and final-buffer clipping in both modes, and rejects invalid build
selections. Retain `python tests\pico-ack.tests.py` and the process-local
`RemoteSigned` runner command documented below.
At step1 closeout, no new firmware had been uploaded and no 12-bit hardware
capture was accepted. Step3 below records the later finite hardware test.
The hardware target remains **two analogue channels at 200 kS/s each**; sustained USB
throughput, lower-frequency triangle/stepped-DC checks and the supplementary
20 kHz XIAO DAC triangle are still pending. Three channels are supported in
source, not authorised for a 200 kS/s-per-channel test (500 kS/s aggregate ceiling).

## 12-bit step2: offline images and desktop protocol readiness

Both `build\pico-7bit\pico_sdk_sigrok.uf2` and
`build\pico-12bit\pico_sdk_sigrok.uf2` are generated and validated for **RP2040**.
Each has 272 blocks / 139,264 bytes. Validation checks family ID `0xE48BFF56`,
flash addresses, block numbering, magic values, exact BIN payload and zero
padding; corrupted/truncated/wrong-board images are rejected.
Existing ELF/BIN outputs and the `7bits` checkpoint are retained.

The offline converter is pinned **picotool 2.1.0**, source commit
`df21059f7ca6f1babc7f1f3b92122cacffc85951`, installed at
`C:\Users\localuser\.pico-sdk\picotool\2.1.0\bin\picotool.exe`.
Its only local source patch adds `<cstdint>` to `cli.h`, required by the
selected GCC/G++ 16.2.0. USB access and signing/hashing support are excluded.
No compiler versions or existing firmware build configurations were changed.
For repeat offline conversion, with `C:\msys64\ucrt64\bin` on PATH:

```powershell
& "$env:USERPROFILE\.pico-sdk\picotool\2.1.0\bin\picotool.exe" uf2 convert `
    .\build\pico-12bit\pico_sdk_sigrok.elf `
    .\build\pico-12bit\pico_sdk_sigrok.uf2 --family rp2040
```

The managed libsigrok correction now also **rejects malformed, non-numeric,
non-positive or out-of-range multi-byte analogue scaling**, rather than
silently using the seven-bit scale. The legacy one-byte behavior is preserved.
`python scripts\apply-libsigrok-fixes.py --check` verifies both corrections exactly.
The Windows driver was incrementally rebuilt with the configured UCRT64 GCC
16.2.0 / GNU Make 4.4.1, **without `make install`**.
The existing shared MSYS2 installation and accepted seven-bit runtime remain
unchanged. PulseView itself does not require a rebuild for this protocol format.

A separate development runtime contains the rebuilt driver:
`build\windows-gui-12bit\pulseview.exe`. To reproduce staging into a **new or
empty** destination, use the explicit driver override:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned `
    -File .\scripts\stage-windows-runtime.ps1 `
    -DestinationPath .\build\windows-gui-12bit `
    -LibsigrokDllPath .\build\sources\libsigrok\.libs\libsigrok-4.dll
```

Run `python tests\pico-upgrade.tests.py` with verified UCRT64 GCC and pkg-config
on PATH, alongside the step1 suites. The **41 host cases** validate UF2 integrity,
actual firmware identification/configuration and existing driver metadata
parsing, including five multi-byte error cases and preserved legacy fallback.
The isolated PulseView `--version --dont-scan` check passes with its new DLL.
Offscreen Qt reports missing local font-directory warnings; visible GUI
usability is not certified by that smoke check.

**During step2, no firmware upload, port scan, rewiring or hardware acquisition occurred.**
Its 200 kS/s-per-channel result is configuration/payload accounting only
(800,000 bytes/s for two 12-bit channels), not measured sustained throughput.
Actual two-channel acquisition, waveform fidelity and XIAO DAC stimulus work
remain pending. The next upload requires approval of the actual 12-bit UF2.
See `build\logs\12bit-step2.json` for hashes and verification evidence.

## 12-bit step3: finite dual-channel hardware capture

**GO for one finite capture only.** The approved RP2040 12-bit UF2 was flashed;
the device returned `SRPICO,A032D21,02` and `806x0` for all three analogue
scale queries. Commands are newline-terminated, but these replies are not.
The isolated runtime was launched with `--clean --dont-scan --driver
raspberrypi-pico:conn=COM66` after identifying Pico and XIAO on separate ports.
The user reported correcting a wiring error before acquisition.

Using the unchanged XIAO D10 square wave connected to GP26/A0 and GP27/A1
with common GND, exactly one acquisition ran with **A0/A1 only**, **200 kHz**
per channel, **20 k samples** per channel and no trigger. A2 and all digital
channels were disabled. The GUI returned to **Run** and displayed both traces.
The user saved the existing capture after automation timed out reading the
native **Save File** dialog; no replacement acquisition was performed.

The saved [capture](build/captures/12bit-step3-dual-analog.sr) passes ZIP CRC,
exact channel/rate metadata and two 80,000-byte little-endian float32 payloads:
**20,000 samples per channel, 100 ms**. Each channel contains 99 complete cycles;
every complete cycle meets the existing **950-1050 Hz / 45-55% duty** checks.
Measured mean frequencies are approximately **1000.910 Hz (A0)** and
**1000.859 Hz (A1)**. Both channels retain the nominal **806 microvolts/code**
grid, including adjacent ADC codes. See the
[step3 evidence](build/logs/12bit-step3.json) for hashes and measurements.

This is not sustained real-time USB throughput, calibrated timebase/voltage,
12-bit effective accuracy, bandwidth or full GUI-usability certification.
Both channels reach ADC code 4095, limiting high-level amplitude conclusions.
Three-channel hardware acquisition, XIAO DAC stimulus work and Pico2 remain
untested. No human acceptance was automatically recorded in the historical
seven-bit ledger; no additional build, flash, acquisition, commit or push was
performed during the final save/validation resume.

## 12-bit step4: sustained dual-channel capture

**NO-GO for the requested 10 seconds.** The first attempt failed to start on
COM66. After device reselection, the host received a firmware abort marker
after 108,544 payload bytes, exactly one DMA half (135.68 ms of sampling).
No completed step4 archive has been verified. The [step3 capture](build/captures/12bit-step3-dual-analog.sr)
remains the verified finite result.

The firmware currently makes 5,428 USB writer calls per full DMA half. A
64-byte analogue batch would need 1,696; TinyUSB can combine writes, so these
are **not** measured USB packet counts or proof that batching fixes the abort.
See the [step4 evidence and proposed diagnostic](build/logs/12bit-step4.json).

Gate 2 UART diagnostics confirmed that DMA completed two halves before the
sender finished the first. The Gate 3 firmware candidate batches 64 bytes only
for two analogue channels at 12 bits with no digital channels. It keeps the
end-of-half flush, sample encoding and DMA overrun checks unchanged. In one
hardware run, the candidate still aborted at the first buffer reuse with
two DMA halves captured and zero sent at the interrupt. The 10-second target
remains NO-GO; see the [UART evidence](build/logs/12bit-step4.json).

**GO for one 20-second run at 100 kS/s per channel.** With the same candidate
firmware, the UART reported all 74 DMA halves sent. The
[saved capture](build/captures/12bit-dual-100ksps-2m.sr..sr) passed CRC,
exactly 2,000,000 samples each on A0 and A1, square-wave timing, and nominal
12-bit code-grid checks. Both channels clipped at code 4095, so this is not
an amplitude calibration or a claim of 12 effective bits.

**GO for one non-clipping 50 Hz triangle after reopening PulseView.** With
the XIAO A0/D0 DAC feeding both Pico inputs, the
[saved capture](build/captures/12bit-dual-50hz-triangle.sr) passed CRC,
20,000 samples per channel at 100 kS/s, and the nominal 12-bit code grid.
The nine complete cycles on each channel measured about 50.04 Hz using
hysteretic crossings to reject recrossings on the DAC steps. Both channels
measured approximately 0.416-2.693 V as reported by the scope, without
clipping. The paired channel difference was 5.43 mV RMS, including the
effect of staggered channel sampling. No independent DC calibration was
performed. Capture SHA-256:
`EBAB9DC2972DBBE51CBD3759DEF5BE0530E9B0DE3BE4C863354179F20E6D0C63`.

**Three-point DC characterization (not a calibration).** The XIAO held
three DC levels while a multimeter measured the loaded node shared by both
Pico inputs. All three archives passed CRC and contained exactly 20,000
non-clipped samples per channel at 100 kS/s on the nominal 12-bit code grid.

| Capture | Meter (V) | A0 mean (V) | A1 mean (V) |
|---|---:|---:|---:|
| [Level 1](build/captures/12bit-dual-dc-level1.sr) | 0.6182 | 0.627800 | 0.627743 |
| [Level 2](build/captures/12bit-dual-dc-level2.sr) | 1.5448 | 1.553611 | 1.553384 |
| [Level 3](build/captures/12bit-dual-dc-level3.sr) | 2.4732 | 2.482775 | 2.482780 |

All six means were 8.58-9.60 mV above the meter, and channel means differed
by at most 0.23 mV at the same level. Across the six traces the sample
standard deviation was 1.84-2.07 mV. A three-point fit estimates offsets
of +9.35 mV (A0) and +9.20 mV (A1); meter uncertainty, other voltage levels,
and temperature effects were not characterized. No correction was applied.

**10 kHz nominal full-scale triangle.** One short [capture](build/captures/12bit-dual-10khz-fullscale-triangle.sr)
on the 64-byte Pico firmware passed CRC, exactly 20,000 samples per channel
at 200 kS/s, and the 12-bit code grid. A0 and A1 each contained 1,000
complete cycles at about 10.005 kHz. Observed full-record endpoints were
0.000806-3.300570 V (A0) and 0.002418-3.300570 V (A1); typical cycle spans
were 3.284 Vpp. ADC code 4095 occurred in 340 and 306 cycles, respectively.
The upper peak therefore cannot be independently measured from this capture.
The generator is stepped and the scope samples nominally 20 times per cycle;
this is not an unclipped bandwidth or calibrated amplitude test. Capture
SHA-256: `447AD23C4B0628C8BE3420FEE6650F680D91B926B207BE5758341B848746936D`.

## Targets and scope

- Windows x64.
- Debian 12 i386, with a lightweight desktop, on an Asus Eee PC 1000H,
  deferred until the Windows version is complete.
- Required: dual-channel analog acquisition and logic analysis.
- Optional: external triggering, only if it does not delay core functionality.
- Windows 32-bit is out of scope.
- User-confirmed board: Raspberry Pi Pico (RP2040), connected by USB.
  Approved baseline UF2 flashed; post-flash identification passed.
  step7 used approved direct XIAO D10 to GP26/A0 wiring with common ground.

Basic Windows/Pico operation is verified below; practical analog bandwidth,
calibration, sustained acquisition performance and long-term hardware
reliability remain unverified. Debian 12 i386 LTS is
scheduled through 30 June 2028, with package-specific coverage limitations.

## Current tested Windows bench setup and recovery

These instructions describe the accepted RP2040/XIAO bench tests, not a
protected general-purpose oscilloscope input or a redistribution-ready release.
They do not authorize a new acquisition, rewiring or flash by themselves.
Historical milestone closeouts below describe the state at their own dates.

### Hardware and runtime

- Pico: RP2040, unchanged accepted sigrok-pico firmware, protocol `02`.
- Generator: original XIAO SAMD21, nominal 1 kHz/50% on **D10 (PA06)**.
  Remove the expansion-board microSD card: D10 also serves its MOSI connection.
- Approved test wiring: XIAO D10 to Pico **GP26/A0**, **GP27/A1** and
  **GP2/D2**, with common GND. Disconnect power before changing wires.
  Remove any A1-to-GND test jumper before connecting GP27 to D10.
  Never join power outputs or competing signal drivers.
- The approved direct connection is a 0-3.3 V GPIO signal. An optional series
  resistor provides fault-current protection, not voltage attenuation.
  Do not apply unknown, negative or over-range voltages to Pico inputs.
- Disconnect USB in the order **XIAO first, Pico second**. Reconnect
  **Pico first, XIAO second**. Freshly identify both application ports;
  COM66/COM25 were observed during testing, not permanent assignments.
- Use `build\windows-gui\pulseview.exe` with its corrected
  `libsigrok-4.dll`, SHA-256
  `856E8443E3B56FE1CCDD39D873F6D06D45DFF80DFFA6623DFD94180BC5521447`.
  The executable SHA-256 is
  `8BB23CC2DFDF71A0011ED2F6501B4026EB121BA72430F7F9235C259F6D91D1DB`.

Passively identify application ports before access:

```powershell
Get-CimInstance Win32_PnPEntity |
    Where-Object {
        $_.PNPDeviceID -match 'VID_2E8A&PID_000A|VID_2886&PID_802F' -and
        $_.Name -match '\(COM\d+\)'
    } | Select-Object Name, Status, PNPDeviceID
```

For a fresh approved launch, enter the verified Pico port rather than selecting
an arbitrary port or scanning all serial devices:

```powershell
$picoPort = Read-Host 'Enter the freshly verified Pico COM port'
& .\build\windows-gui\pulseview.exe --clean --dont-scan --driver "raspberrypi-pico:conn=$picoPort"
```

Close or recover an existing session before launching another one against the
same device. `--clean` starts with fresh settings; reapply channels, trigger,
sample count and sample rate.

### Acquisition settings and expected results

| Accepted test | Enabled channels | Sample rate | Sample count | Trigger | Expected saved data |
| --- | --- | --- | --- | --- | --- |
| Dual analog | A0, A1 only | **100 kHz** per channel | **10 k samples** per channel | No trigger | Two 10,000-sample float32 channels, 100 ms |
| Basic logic/recovery | D2 only | **100 kHz** | **10 k samples** | **Trigger on falling edge**, **Pre-trigger capture ratio 0%** | 10,000 three-byte samples; starts LOW; first transition 45-55 |
| Logic regression/repeat | D2 only | **200 kHz** | **20 k samples** | **Trigger on falling edge**, **Pre-trigger capture ratio 0%** | 20,000 three-byte samples; starts LOW; first transition 90-110 |

Disable all other channels. Before analog-only acquisition, clear any retained
logic trigger using **No trigger**. Rate/count selection must update the
displayed value, not only a highlighted popup row; keyboard navigation followed
by Return committed the historical tested selectors. For background desktop
automation, prefer opening the selector, scrolling its list to the required
visible option, clicking that option and verifying the displayed value. This
successfully selected **2 M samples** after foreground keyboard delivery failed.
Do not repeat long keyboard batches or bypass focus checks.

Discover owned popups through the grouped app inventory and bind the popup
itself before inspecting its controls. A main-window observation can omit an
open popup. Native **Save File** accessibility reads have timed out even with
minimal tree depth; manual saving of the existing capture was required in
12-bit step3. These are tested workflow mitigations, not a repair of the
computer-use engine.

For digital capture, select **Trigger on falling edge** on D2. Use the
**Pre-trigger capture ratio** spin control until it displays **0%**, close
the popup, then reopen it and verify **0%** again. Keyboard text entry alone
failed to commit this value during step13; a displayed selection or successful
automation action is not proof of the device setting.

Click **Run** only after approval and settings verification. A completed finite
capture must return to **Run** and render the expected channels. If it stalls
or saved data fail the agreed checks, stop the exercise and investigate rather
than issuing further captures. A no-signal trigger timeout has not been tested.
Every measured complete cycle must meet **950-1050 Hz** and **45-55% duty**;
partial end cycles are excluded. Analog acquisition is multiplexed, not
simultaneous sampling; voltage and nominal sample timebase are uncalibrated.

### Saving and reopening

Use **Ctrl+S** on the actual **Save** control. If **Save File** appears, enter a
new full path in **File name:** and click **Save**. Never overwrite an accepted
capture. After another Run, PulseView can retain the directory while resetting
the session name to `Session 1`; Save may write the extensionless
`build\captures\Session 1` automatically. Verify its fresh write time and copy
it immediately to a unique `.sr` name before another capture.

Use **Ctrl+O**, **Open File**, **File name:** and **Open** to reopen a saved
capture. The title/channels must match, hardware controls disappear and the
button reads **Reload**. **Zoom In**, **Zoom Out**, **Zoom to Fit** and
horizontal/vertical scrolling were exercised on saved files.
Save/reopen round trips preserve decompressed sample data and metadata;
the ZIP hash may change because timestamp fields change. Keep original hashes.
Save As split-menu access and `.pvs` setup restoration remain unverified.
Opening a file does not authorize a new hardware acquisition.

### Tested reconnect recovery

1. Save completed data while the GUI is responsive. Follow the safe USB
   disconnect/reconnect order above and verify both ports disappear/reappear.
2. On the device split menu, reselect the existing **Raspberry Pi PICO** entry.
   This closed/reopened the connection without restarting PulseView in step10.
   Do not use Space to activate toolbar controls: it is the global Start/Stop
   shortcut and previously started an unintended stale-device acquisition.
3. Reapply **D2 only**, **100 kHz**, **10 k samples**,
   **Trigger on falling edge** and independently verified
   **Pre-trigger capture ratio 0%**. A separately approved recovery capture
   must meet the corresponding table row and waveform thresholds.
4. If there is no usable existing-device entry, **Connect to Device** supports
   **RaspberryPI PICO (raspberrypi-pico)**, **Serial Port**, the explicitly
   verified Pico COM port, **Scan for devices using driver above**, selection
   of **Raspberry Pi PICO with 24 channels**, then **OK**. Do not leave the
   serial selector on the XIAO port. This dialog path was used in step13;
   it is not the same-process reconnect evidence from step10.
5. If the app or automation becomes unresponsive, preserve saved evidence and
   stop. Request explicit approval before discarding unsaved data or terminating
   a process. When automation was blocked, the user closed PulseView and used
   VS Code **Developer: Reload Window** before a controlled relaunch.
   That restart is recovery preparation, not proof of restart-free USB recovery.

The exact ACK correction is applied/verified by
[scripts/apply-libsigrok-fixes.py](scripts/apply-libsigrok-fixes.py);
`--check` verifies read-only and rejects pristine or unexpectedly modified
source. [scripts/build-windows.sh](scripts/build-windows.sh) applies it before
an explicitly requested incremental libsigrok build. Verify the IDE-selected
CLI/toolchain before any build; never clean, update or reinstall to recover
without approval. No build or firmware change is required for these instructions.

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
| step11 | Corrected-driver dual-analog and logic acquisition-setting regression |
| step12 | Capture save/reopen usability, zoom, scrolling and configuration switching |
| step13 | Bounded 15-minute repeat-acquisition exercise and memory observations |
| step14 | Reproducible runtime staging, dependency hashes and licensing/source gaps |
| step15 | Tested setup/recovery documentation and remaining acceptance review |

step10 is not the final project step or long-term stability certification.
UART generation and decoding tests are excluded from these milestones.
Fresh-machine validation remains a subsequent Windows release gate.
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

Ask the assistant **"run test5"** (or test1 through test15) to rerun the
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
| test11 | step11 | Accepted corrected-driver dual-analog and logic acquisition regression |
| test12 | step12 | Accepted saved-capture save/reopen, zoom, scrolling and switching usability |
| test13 | step13 | Accepted 15-minute repeat-acquisition and memory-observation evidence |
| test14 | step14 | Accepted reproducible runtime staging, dependency hashes and licence/source gap inventory |
| test15 | step15 | Accepted tested setup/recovery documentation and remaining acceptance review |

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
accepted; step6 upload, step7 A0, step8 dual-channel and step9 digital/trigger
checks are accepted. step10 and legacy
acquisition/recovery/Debian checks remain pending.

### step7 capture and recovery: 2026-12-29

**GO, user accepted:** one approved A0-only finite capture completed
with **100 kHz** and **10 k samples**, no trigger configured, and all other
channels disabled. Zoom to Fit displayed a periodic two-level waveform over
approximately 100 ms. A series resistor is optional fault-current protection,
not a requirement for the approved direct 0-3.3 V GPIO connection.

The initial 30-minute attempt correctly ended **NO-GO** because Save File
accessibility stalled and no capture file could be verified. That timestamped
report is preserved. During subsequently requested recovery, the user dismissed
the blocked dialog once. Automation regained access, used **Ctrl+S** targeted
at the concrete **Save** button rather than a synchronous button invocation,
entered the full destination in the accessible native dialog and saved the
original capture. No repeat acquisition was needed.

The saved `build\captures\step7-a0.sr` is 1,056 bytes, SHA256
`32B50BF3D302942401290E6FB0D9437C0CF7092EBF72EE49CE21A2D7CD0018E0`.
Its ZIP CRC, A0-only metadata and 10,000 float32 samples were verified.
Across 99 complete rising-to-rising cycles, mean frequency was
**1,000.303 Hz** and mean duty **50.005%**. Every complete cycle passed
**950-1,050 Hz** and **45-55%**: individual frequencies were
1,000-1,010.101 Hz and duties 49.495-50.505%.

Detailed hash-backed measurements and the percentile-midpoint edge-detection
method are in `build\logs\pico-step7-a0-measurement.json`. ADC levels were
approximately 0.0514/3.2639 V, uncalibrated; timing uses the nominal Pico sample
rate, not an independently calibrated reference. The user accepted step7 GO.
No firmware changes, uploads, CLI installation/build, commits or pushes occurred.
PulseView is left open with the saved capture; no step8 acquisition is authorized.

### step8 dual-channel acquisition: 2026-12-29

**GO, user accepted:** two separately approved A0/A1 captures completed with
**100 kHz per channel**, **10 k samples per channel**, no trigger, and all
other channels disabled. The user confirmed unpowered rewiring and powering
Pico before XIAO for each setup.

| Setup | A0 / GP26 | A1 / GP27 | Result |
| --- | --- | --- | --- |
| First | XIAO D10: 1,000.303 Hz, 50.005% duty | GND: all samples 0.000 V | GO |
| Second | XIAO D10: 1,000.404 Hz, 49.990% duty | XIAO D10: 1,000.303 Hz, 50.005% duty | GO |

The A1-to-GND jumper was removed before connecting A1 to D10. Common GND
was maintained; no power outputs were joined. A1 changed from grounded to
waveform while A0 remained valid. Each waveform had 99 complete cycles, all
within **950-1,050 Hz** and **45-55% duty**.

Native captures are `build\captures\step8-a0-wave-a1-ground.sr` and
`build\captures\step8-both-wave.sr`. CRC, A0/A1 metadata, exact sample counts
and SHA256 hashes were verified. Detailed measurements/hashes are in
`build\logs\pico-step8-dual-measurement.json`.

After Run resets the session name, PulseView retains its save directory:
**Save** can therefore write an extensionless `Session 1` there without
opening a dialog. Each dataset was preserved under its unique `.sr` name
before proceeding. Existing step7 capture bytes were preserved.

This verifies concurrent dual-channel acquisition and basic channel
distinction/response. The Pico ADC multiplexes its inputs; this is **not
simultaneous sampling**, independent calibration, bandwidth, phase/skew,
isolation or crosstalk certification. Exactly two captures were performed;
no firmware changes, uploads, builds, commits or pushes.
Final approved wiring has both GP26/A0 and GP27/A1 on XIAO D10 with common
GND. PulseView remains open with both waveforms; step9 has not started.

### step9 digital capture and host-side triggering: 2026-12-29

**GO, user accepted:** XIAO D10 was connected to Pico **GP2**, displayed as
**D2**, with common GND and separately confirmed unpowered wiring. Existing
analog wires remained connected, but all analog inputs and D3-D22 were
disabled. Two approved finite captures used **100 kHz**, **10 k samples** and
**Pre-trigger capture ratio: 0**.

| D2 Trigger selection | Frequency | Duty | First saved sample | First transition |
| --- | --- | --- | --- | --- |
| Trigger on rising edge | 1,000.606 Hz | 49.959% | HIGH | Sample 50 |
| Trigger on falling edge | 1,000.303 Hz | 49.995% | LOW | Sample 50 |

Both completed promptly and returned to **Run** within the agreed 10-second
waiting bound. All 99 complete cycles in each capture passed **950-1,050 Hz**
and **45-55% duty**. Opposite initial half-periods match the configured
trigger polarities at 0% pretrigger. The pinned Pico driver performs host-side
`soft_trigger_logic_check`; this does not establish an external hardware trigger.

Native captures are `build\captures\step9-d2-rising.sr` and
`build\captures\step9-d2-falling.sr`. CRC, D2-only metadata and exactly
10,000 samples were verified. Logic units contain three little-endian bytes per
sample, with D2 in bit zero; bytes must not be mistaken for separate samples.
Hashes, complete-cycle measurements and method are in
`build\logs\pico-step9-logic-trigger-measurement.json`.

This is a basic digital/host-trigger polarity smoke test, not trigger-jitter,
pretrigger-depth, no-signal timeout or calibrated timing certification.
Exactly two acquisitions occurred; no firmware changes, uploads, builds,
commits or pushes. PulseView remains open with D2-only falling-edge trigger
and 0% pretrigger. Final approved wiring retains XIAO D10 to GP2/D2 and both
GP26/A0 and GP27/A1, with common GND. step10 has not started.

### step10 repeat/reconnect attempt: 2026-12-29

**NO-GO; acceptance remains pending.** Three approved D2-only falling-edge
captures at 100 kHz, 10 k samples and 0% pretrigger passed CRC, metadata,
sample-count and waveform checks. Mean frequency/duty: repeat1 and repeat2
1000.303122 Hz/50.005102%; repeat3 1000.202061 Hz/50%. Each contained 99
complete cycles, all within 950-1050 Hz and 45-55% duty. The unique captures
`build\captures\step10-repeat1.sr` through `step10-repeat3.sr` are preserved.

PulseView PID 22260 private memory rose from 113,745,920 bytes before repeats
to 117,551,104 bytes after repeat3 (+3,805,184 bytes). This short observation
neither establishes a leak nor proves bounded memory. The user confirmed
electrically safe USB removal (XIAO first, Pico second) and reconnection
(Pico first, XIAO second); passive device metadata confirmed disappearance
and re-enumeration. That alone does not demonstrate acquisition recovery.

Opening Connect to Device stalled automation; the user cancelled that dialog.
Reselecting the existing device also timed out, followed by unavailable desktop
automation. The user reported a ghost dropdown rectangle and then a PulseView
title bar marked Not Responding. The root cause is not established.
**No recovery capture was taken.** The application was not terminated or
restarted. Final blocked-process private memory was 109,207,552 bytes and
working set 111,415,296 bytes; lower values do not prove successful recovery.

Hashes, complete-cycle results and seven process-memory observations are in
`build\logs\pico-step10-repeat-recovery-measurement.json`. All five earlier
accepted capture hashes were reverified unchanged. No firmware changes,
uploads, builds, commits or pushes occurred. step11 has not started.

#### Bounded follow-up investigation

The earlier claim of zero recovery acquisition attempts is withdrawn. The
automation's Space-key fallback at 21:49:06.874 likely invoked PulseView's
global Start/Stop shortcut instead of the intended Connect action. A new busy
thread appeared at 21:49:07.331; the GUI thread was subsequently waiting.
An acquisition may therefore have started and stalled before device reselection.
No successful recovery capture exists, and no captured stack establishes the
executing function. Do not retry Space to activate unrelated toolbar controls.

An offline error-injection test compiled the actual desktop libsigrok
`send_serial_w_ack` helper with the verified UCRT64 GCC 16.2.0-9 compiler.
It reproduced indefinite retry when serial reads return negative errors.
It also showed that a failed command write can incorrectly report success if
an ACK follows. A proposed correction, tested only in temporary compilation,
exits on drain errors and propagates write failure. Four injected cases passed,
including the unchanged successful drain/ACK case.

Detailed evidence is in `build\logs\pico-step10-driver-error-repro.json` and
`build\logs\pico-step10-wait-chains.json`. This confirms helper defects, not
the frozen thread's stack or hardware recovery. No application source,
installed DLL, staged runtime or firmware was changed; no restart was performed.
Resume with a reproducible desktop-driver correction and focused validation,
then restart/reselect the actual Pico connection without shortcut ambiguity
and rerun the agreed recovery test. step10 remains NO-GO.

#### step10 corrected-runtime closeout: 2026-12-30

**GO, accepted by the user:** three repeats and one post-reconnection capture
passed at D2-only, 100 kHz, 10 k samples, falling edge and 0% pretrigger.
All 99 complete cycles in each capture met 950-1050 Hz and 45-55% duty.
Mean frequency/duty: repeat1 1001.517451 Hz/50.005102%; repeat2 and repeat3
1001.416144 Hz/50%; recovery 1000.808734 Hz/50.010203%.

The desktop libsigrok ACK helper correction is reproducibly applied by
`scripts/apply-libsigrok-fixes.py` during `scripts/build-windows.sh`. It stops
on negative serial-drain reads and propagates command-write failure. The
script verifies pinned source and rejects unexpected tracked changes instead
of overwriting them. It accepts either pristine source or the exact managed
correction, so incremental builds can be repeated. This is a desktop-driver
change, not a Pico firmware change.

With the verified MSYS2 UCRT64 environment, run the focused regressions with
`python tests/pico-ack.tests.py` after applying the fix or building libsigrok.
The tests compile the actual helper and inject negative reads, data followed
by error, successful drain/ACK and write failure. All four passed. An incremental
libsigrok build/install succeeded; only the corrected `libsigrok-4.dll` was
restaged and its runtime-manifest entry updated. DLL SHA256:
`856E8443E3B56FE1CCDD39D873F6D06D45DFF80DFFA6623DFD94180BC5521447`.
The existing PulseView executable is unchanged.

The user closed yesterday's frozen PulseView and reloaded VS Code before
today's test. During the measured USB recovery cycle, the same new PulseView
PID 3692 survived without restart. Safe disconnect (XIAO first, Pico second)
and reconnection (Pico first, XIAO second) were passively verified. Reselecting
the existing Raspberry Pi PICO menu entry closed/reopened its connection;
no scan was required. Device reselection recreates the acquisition session:
reapply **Trigger on falling edge**, and verify **Pre-trigger capture ratio**
0, sample count, rate and enabled channels before Run. Do not use Space to
activate unrelated buttons: it is the global Start/Stop shortcut.

Private memory was 101,269,504 bytes before repeats, 114,900,992 after repeat3
(+13,631,488) and 121,704,448 after recovery (+20,434,944). These are short
observations, not bounded-memory or leak certification. Captures are preserved
as `build\captures\step10-corrected-repeat1.sr` through
`step10-corrected-repeat3.sr`, plus `step10-corrected-recovery.sr`.
Hashes, waveform results and seven memory observations are in
`build\logs\pico-step10-corrected-repeat-recovery-measurement.json`;
binary-change evidence is in `build\logs\pico-step10-corrected-runtime.json`.
Yesterday's failed evidence remains intact. No soak, calibrated timing,
no-signal timeout or external hardware trigger certification is implied.
No firmware changes, uploads, commits, pushes or step11 work occurred.

#### step11 acquisition regression: 2026-12-30

**GO, accepted by the user:** two captures verified the corrected driver with
the existing approved XIAO D10 wiring and unchanged Pico firmware.
A0/A1-only at 100 kHz per channel, 10 k samples per channel and no trigger
measured 1001.112347 Hz on both channels, with duties 49.964289% and 50.025508%.
D2-only at 200 kHz, 20 k samples, **Trigger on falling edge** and verified
**Pre-trigger capture ratio** 0 measured 1001.162967 Hz/50.007614%.
The digital capture starts LOW, with its first transition at sample 100.

Both captures are 100 ms; ZIP CRC, exact enabled-channel/rate metadata and
sample shapes passed. Every one of 99 complete cycles per waveform met
950-1050 Hz and 45-55% duty. Analog samples are float32; digital units are
three bytes per sample, D2 in bit zero. Captures are
`build\captures\step11-dual-analog.sr` and `step11-d2-200khz.sr`.
Hashes, thresholds and cycle results are in
`build\logs\pico-step11-acquisition-regression.json`.

The numbered runner now supports test11 and gates its dedicated acceptance
record; pending acceptance produces NO-GO. The 13 runner regression cases
passed. No new build, upload, rewiring, USB cycle, commit or push occurred.
This is acquisition-setting regression, not bandwidth, calibration,
simultaneous ADC sampling, decoding or long-term stability certification.
PulseView is left at D2-only, 200 kHz/20 k samples, falling edge and 0% pretrigger.
step12 has not started.

#### step12 saved-capture usability: 2026-12-30

**GO, accepted by the user:** saved analog and logic data were
tested without new hardware acquisition. Separate
`build\captures\step12-analog-roundtrip.sr` and
`build\captures\step12-logic-roundtrip.sr` copies were exported using Save.
Fresh write times, ZIP CRC and equality of every decompressed archive member
against the accepted step11 originals passed: A0/A1 each 10,000 float32 samples
at 100 kHz; D2 20,000 three-byte samples at 200 kHz. Reload rendered both
configurations correctly, and opening analog, logic, then analog files switched
the visible channels without a hang.

Zoom In reduced the visible time span from the full 100 ms to approximately
36-64 ms; a digital horizontal scrollbar drag shifted it to 50-78 ms.
Zoom Out expanded it to 44-86 ms, and Zoom to Fit restored the full capture.
Changing the analog vertical scrollbar from -647 to -300 moved both traces
upward. These are saved-file operations, not hardware acquisition settings.

Save As split-menu access was not verified; existing-path Save was tested on
separate copies instead. An early Save-control action re-saved the step11
analog original. Only eight ZIP timestamp fields changed; they were restored
only after reproducing its exact accepted SHA-256. Both original capture
hashes are now unchanged. Save also writes `.pvs` sidecars; setup-file
restoration is not certified by these checks. Evidence and limitations are in
`build\logs\pico-step12-capture-usability.json`. No new acquisition, firmware
change, upload, build, USB cycle, UART test, commit or push occurred.
All 13 runner regressions passed. Pending step12 acceptance correctly produced
test12 NO-GO; after user acceptance the fresh test12 gate passed.
step13 has not started.

#### step13 bounded repeat exercise: 2026-12-30

The separately approved exercise uses D2 only, 200 kHz, 20 k samples,
Trigger on falling edge and Pre-trigger capture ratio 0%. Sixteen captures
are scheduled across 15 minutes, each saved under a unique
`build\captures\step13-corrected-repeatNN.sr` name and checked for ZIP CRC,
exact metadata, 20,000 three-byte samples, initial LOW, first transition
90-110 samples and every complete cycle within 950-1050 Hz / 45-55% duty.
The same PulseView process is observed for responsiveness, private/working-set
bytes, handles and threads between acquisitions.

The initial capture failed alignment because keyboard entry had not committed
the pretrigger change: reopening showed 10%, initial HIGH and first transition
62. The exercise stopped immediately. Ten spin-down clicks and independent
reopening verified 0%, then the user separately approved restarting. Failed
evidence remains `build\captures\step13-repeat01.sr`; corrected results and
memory observations are in
`build\logs\pico-step13-bounded-repeat-exercise.json`.
**GO, accepted by the user:** all sixteen corrected captures passed, each with
99 complete cycles, initial LOW and first transition 99-100 samples.
Mean frequencies were 1000.758-1001.011 Hz and duties 49.982-50.043%.
The 900-second schedule spanned 903.101 seconds between actual first/last
acquisition starts; scheduling includes UI and verification overhead.
All 312 nonuniform memory observations found PulseView responsive. Private
bytes increased from 180,461,568 to 190,812,160 (+10,350,592 bytes); handles
815 to 835 and threads 6 to 7. Accepted step11/12 original hashes were
verified intact. All 13 runner regressions passed; pending test13 correctly
produced NO-GO, and its fresh accepted gate passed.
This is a bounded-duration repeat exercise, not continuous acquisition,
leak certification or long-term reliability. No UART tests, firmware changes,
uploads, builds, USB cycles, commits or pushes are included. step14 has not
started.

#### step14 runtime staging and redistribution gaps: 2026-12-30

**GO with caveats, accepted by the user:** development-runtime staging and
the dependency/licence/source gap inventory passed; redistribution readiness
is not certified.
Two fresh outputs, `build\step14-runtime-a` and `build\step14-runtime-b`,
contain identical relative-path/SHA-256 inventories: 3,195 files,
167,865,613 bytes each. Every staged file hash and all 131 PE files' static
imports were verified. An explicit populated destination is rejected before
copying. The running `build\windows-gui` runtime was not replaced; all its
manifested hashes remain valid. Its generated `.pvs` and Python cache files
are outside the original manifest and absent from the fresh inventories.

Verified staging tools are UCRT64 `objdump.exe` (Binutils 2.47) and
`windeployqt-qt5.exe` (Qt 5.15.19), matching the project-selected environment.
The executable and corrected libsigrok DLL retain the accepted hashes.
PulseView, libsigrok and libsigrokdecode source pins match; only the exact
managed Pico ACK correction modifies tracked dependency source. The report
records 35 runtime packages with versions, installed licence-file hashes and
cached binary-archive hashes; all 35 cached archives are available locally.

**Redistribution readiness remains incomplete.** The development stages do not ship a
licence/notice bundle or complete corresponding-source distribution; no
Tcl licence text was found among its installed package file inventory.
The integration repository has no top-level licence declaration. Fresh-machine
validation and a locked environment/archive restore remain pending.
Repeatable staging of this installed environment is not a bit-reproducible
source build or standalone-release certification.

Upstream `COPYING` files contain GPLv3, but representative PulseView and
libsigrokdecode headers permit GPLv2-or-later, while the Pico driver permits
GPLv3-or-later. Preserve per-file notices and obtain a complete distribution
review rather than assigning a single licence from a filename.
Detailed evidence and six redistribution gaps are in
`build\logs\pico-step14-runtime-staging.json`. No acquisition, GUI restart,
firmware change, upload, build, package install/update, commit or push occurred.
All 13 runner regressions passed. Pending test14 correctly produced NO-GO;
the fresh accepted test14 gate passed. Acceptance does not waive the listed
licensing, source-packaging or clean-environment validation caveats.
step15 has not started.

#### step15 documentation and acceptance review: 2026-12-30

**GO with caveats, accepted by the user.** Current bench setup, exact displayed
acquisition values, safe wiring/power order, Save/Open behaviour and tested
reconnect recovery are consolidated above. Save As, setup restoration,
calibration, bandwidth, no-signal timeout and memory bounds are not certified.

The current foundation test5 now verifies the exact approved libsigrok ACK
correction read-only instead of requiring pristine source. Two focused
read-only verification cases and four actual C-helper regressions passed;
the harness used verified UCRT64 GCC 16.2.0-9/x86_64-w64-mingw32.
No application/firmware build occurred. UART capability assertions were
removed from the foundation checker; no UART tests are part of these milestones.
All 13 runner regressions and fresh test5-test14 passed. The available upstream
suite remains 11 cases / 31,457,521 assertions; analog/logic-segment suites
are disabled in its Windows build.

All 29 accepted captures retained their recorded SHA256 hashes and passed ZIP
CRC checks; the initial failed step13 capture is also preserved and verified.
The current EXE and corrected driver hashes are unchanged. The user separately
accepted the legacy basic-acquisition roll-up using steps8/9/11, without new
hardware tests. Evidence is in
`build\logs\pico-step15-documentation-acceptance-review.json`.
Steps11-15 are complete; no further development is started.

### Remaining full-project and release acceptance

- Basic dual-analog and representative D2 logic acquisition are demonstrated
  by accepted steps8/9/11. The legacy `windows-pico-acquisition` record is now
  explicitly accepted on that evidence, not calibration/bandwidth/decoding proof.
- `windows-usability-recovery` remains pending because its **bounded-memory**
  criterion is not certified. Visible GUI/file usability and one corrected,
  restart-free USB recovery are accepted in steps10/12; step13 provides
  bounded-duration observations, not leak or maximum-memory certification.
- Step14 is GO with caveats. Licence/notice and complete corresponding-source
  packaging, integration licensing, Tcl licence evidence and a locked
  environment restore remain incomplete. A clean Windows VM/PC is a proposed
  standalone-runtime verification gate, not a requirement to build/use this
  bench application or a GPL requirement. Redistribution readiness is not certified.
- Practical bandwidth, calibrated voltage/timebase, extended reliability,
  no-signal trigger timeout and representative decoding remain unverified.
  UART tests are excluded; optional external hardware triggering does not
  block the numbered milestones.
- Debian i386 build/acquisition and Eee PC 1024x600 usability/recovery remain
  deferred and pending until after Windows work.
- Steps6-15 work is preserved in the `7bits` checkpoint; immutable
  `steptest5` checkpoints do not include these later changes.

Detailed review and hash-backed evidence are in
`build\logs\pico-step15-documentation-acceptance-review.json`.
Completing the numbered Windows bench milestones does not certify the broader
instrument or a standalone distribution. No new acquisition, flash, package
change, commit or push occurred during this review.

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

To preserve a running development stage or test reproducibility, pass an
explicit new/empty directory. Populated explicit destinations are rejected
before copying; the default destination retains its existing behaviour.
Inventories are sorted by path.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\stage-windows-runtime.ps1 -DestinationPath .\build\step14-runtime-a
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
At step5 no XIAO upload or physical signal verification had occurred; the
subsequent approved upload is recorded below. Accepted waveform checks are
recorded under steps7/8 above; calibration remains unverified.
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

## step6: verified XIAO generator upload

**GO, user accepted on 2026-12-29:** freshly identified the original XIAO
SAMD21 separately from the Pico, then performed one separately approved upload
of the saved `steptest5` D10 firmware. The user confirmed microSD removal,
disconnected D10/signal jumpers and replacement of the existing sketch without
a backup.

The 11,380-byte firmware SHA256 is
`E1A5B135FF9DAF9BB678FCB965D4BC54280C56C846C0DFFC42D72EDD49ADE667`.
A 1200-bps reset produced a VID 2886/PID 002F bootloader at the same physical
USB location. The installed PlatformIO BOSSA 1.7 uploader used that explicitly
verified port, avoiding automatic port selection and rebuilding. It reported
Atmel SMART device `0x10010005`, successful writing and device checksum
verification of all 11,380 bytes, exit 0 and CPU reset. A healthy application
USB device, VID 2886/PID 802F, then reappeared at the same location.

This is flash checksum verification plus USB restart, not a physical D10
voltage/frequency/duty test. No Pico port was opened and no acquisition occurred.
Detailed device/port evidence remains local in ignored
`build\logs\xiao-step6-upload.json` and stdout/stderr logs. Re-identify the actual
port before future access. Physical waveform checks and safe Pico wiring belong
to step7. The existing `steptest5` tags are unchanged.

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
