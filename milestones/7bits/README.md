# 7bits: Windows bench checkpoint

This checkpoint preserves the existing seven-bit acquisition state. It does not
fix analogue resolution or certify an oscilloscope's measurement performance.
Accepting the seven-bit firmware limitation was the assistant's choice, not the
user's; see [lessons learned](../../lessons_learned.md).

## Saved repositories

All four project repositories use the annotated tag `7bits`:

- Integration: `AtmosphEng/pico-scope-desktop`.
- Unchanged Pico firmware: `AtmosphEng/sigrok-pico`, commit
  `9b7d1442be236d38c87959eb1475ce17a6e2cdd9`.
- Unchanged frontend: `AtmosphEng/pulseview`, commit
  `af02198741b4e57c9f9b796bd5e6c0f2ae9f2f2b`.
- Separate private generator: `AtmosphEng/xiao_samd21_waveform_generator`.
  Its source and firmware binaries remain in that private repository.

The two unchanged forks need tags, not new commits. `steptest5` is unchanged.
The upstream dependency checkouts remain pinned to
[dependencies.json](../../dependencies.json). The exact managed libsigrok ACK
correction is saved as `libsigrok-ack.patch`, a corrected source snapshot and the
shared [application/check helper](../../scripts/apply-libsigrok-fixes.py).
Do not commit that correction inside the live dependency checkout: its verifier
intentionally checks the original pinned HEAD plus the managed change.

## Included binaries and evidence

- `pulseview.exe` and `pulseview-test.exe`: existing native Windows executables.
- `libsigrok-4.dll`: the tested desktop ACK-error correction.
- `pico_rel3_baseline.uf2`: the exact previously approved, flashed Pico image.
- Upstream PulseView/libsigrok COPYING files and the live runtime manifest.
- `captures/`: 29 accepted captures and the preserved initial failed step13
  capture, with original SHA256 hashes and ZIP CRC verification.
- `reports/`: accepted steps7-15 measurements, step6 upload/identification
  evidence and the bounded-repeat logs.
- `results/`: immutable current test5-test15 GO snapshots.
- `manifest.json`: SHA256 hashes, byte counts, source pins and checkpoint limits.

The test snapshots preserve their historical verification timestamps and
integration HEADs; they are not rewritten to pretend the checkpoint commit was
tested earlier. Six focused managed-fix/ACK cases, 13 runner regressions and the
available upstream Windows suite of 11 cases / 31,457,521 assertions passed
before checkpointing. tcMenu is not used.

## Limits and restoration

The verified nominal rates are A0/A1 at 100 kS/s per channel and D2-only at
200 kS/s. Three-channel analogue sampling, 12-bit sample preservation,
calibrated accuracy/timebase, practical bandwidth, decoding, bounded memory and
dedicated hardware triggering are not established by this checkpoint.

These executables require the existing verified MSYS2 UCRT64 dependencies.
The full runtime/package cache is not copied here. Standalone distribution,
complete licence/source bundling, locked-environment restoration and fresh
Windows validation remain deferred; this is not redistribution certification.

On the verified host, the executable and corrected DLL can be restored to the
existing staged runtime, without overwriting its other dependencies. Alternatively
restore the pinned sources and apply the shared correction before an incremental
build with the verified toolchain. Do not flash, clean or change packages merely
to restore this checkpoint.

Capture/report paths retain their original bench locations; use the archived
filenames and manifest to locate the immutable copies. Debian/Eee PC and UART
tests are excluded from this checkpoint's new work.
