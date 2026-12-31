# 12bit: Windows bench checkpoint

This checkpoint saves the Windows development bench, not a standalone
distribution. The original `7bits` milestone remains unchanged. tcMenu is
not used.

## What was verified

- At 100 kS/s per channel, A0 and A1 each captured 2,000,000 samples in one
  20-second run using the 64-byte batching firmware. The saved archive passed
  CRC, channel/count checks, square-wave timing and the nominal 12-bit code grid.
- At 200 kS/s per channel, a 100 ms A0/A1 capture of the nominal 10 kHz
  full-scale triangle passed CRC and sample count; both channels clipped at
  the upper ADC rail. Sustained streaming at that rate failed on both the
  original and 64-byte batching images.
- The 50 Hz triangle and three loaded DC levels were captured on both channels
  without clipping. At the three DC levels the scope read about 9 mV above
  the meter. No calibration correction was applied.

This does not certify 12 effective bits, ADC calibration, bandwidth, three
physical analogue channels, or a fresh Windows installation. See the
[bench measurements](../../README.md) and archived step reports.

## Saved repositories and restore inputs

- `AtmosphEng/pico-scope-desktop`: this checkpoint, capture archives, managed
  libsigrok fix, tested Windows executable and DLL, and runtime manifest.
- `AtmosphEng/sigrok-pico`: the pinned firmware submodule, with the exact
  flashed 64-byte image and original 12-bit rollback in its `milestones/12bit`.
- `AtmosphEng/pulseview`: unchanged frontend source, pinned by the submodule.
- `AtmosphEng/xiao_samd21_waveform_generator`: generator source and tested
  50 Hz, stepped-DC and 10 kHz images in its own `milestones/12bit`.

All four use the annotated `12bit` tag. The upstream libsigrok checkout stays
at the [dependency pin](../../dependencies.json); the corrected source and
patch are archived here, and the [managed helper](../../scripts/apply-libsigrok-fixes.py)
applies the same correction. See the archived
[PulseView licence](../7bits/COPYING-PulseView) and
[libsigrok licence](../7bits/COPYING-libsigrok).

On the verified machine, restore the checkpoint executable and DLL into the
existing staged Windows runtime and use the manifest to verify its other
files. MSYS2 packages and the full runtime cache are not included. Firmware
and stimulus images are preserved for reproducibility; restoring the source
does not authorize flashing a device. Capture and report paths in historical
reports are the original bench paths. The 100 kS/s capture's duplicate on-disk
extension was removed only from its milestone copy; archive contents are
byte-identical.

`manifest.json` records byte counts and SHA-256 values for the milestone files.
