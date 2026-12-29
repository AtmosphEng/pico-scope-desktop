# steptest5: Windows foundation checkpoint

The narrowed step5/test5 is GO. Physical acquisition and test6-test10 remain
pending. This is not a completed oscilloscope or standalone Windows release.

## Saved repositories

- Integration: `AtmosphEng/pico-scope-desktop`.
- Unchanged firmware: `AtmosphEng/sigrok-pico`, pinned at
  `9b7d1442be236d38c87959eb1475ce17a6e2cdd9`.
- Unchanged frontend: `AtmosphEng/pulseview`, pinned at
  `af02198741b4e57c9f9b796bd5e6c0f2ae9f2f2b`.
- Separate private generator: `AtmosphEng/xiao_samd21_waveform_generator`.

All four repositories use the exact tag `steptest5`. The two unchanged forks
need only annotated tags on their pinned commits, not new source commits.
The private generator's source and binaries are not copied into this public
integration repository.

## Included binaries and evidence

- `pulseview.exe`: native Windows x64 frontend.
- `pulseview-test.exe`: the available upstream Windows test executable.
- `COPYING-PulseView`: the frontend's upstream GPL licence.
- `results/test5.json` through `results/test10.json`: immutable test snapshots.
- `manifest.json`: SHA-256 hashes of this checkpoint's files.

Git attributes preserve checkpoint bytes without newline conversion, keeping
the recorded hashes stable across checkouts. CRLF is recognized as a line ending
while ordinary trailing-whitespace checks remain enabled.

The frontend and its test executable come from the pinned GPL-licensed source
in the `pulseview` submodule. Corresponding library revisions and the verified
Windows package versions are in [dependencies.json](../../dependencies.json).
The original Pico UF2 files remain in the tagged firmware repository.

The available Windows suite passed 11 cases and 31,457,521 assertions. All 13
runner regression cases passed. The D10 generator compiled successfully;
upload and physical waveform checks have not occurred. tcMenu is not used.

The saved test reports identify the integration HEAD at verification, before
this checkpoint commit; the tested integration changes were then uncommitted.
They preserve the observed results rather than rewriting that historical HEAD.

## Runtime and restoration limitations

These executables require the existing verified MSYS2 UCRT64 dependencies;
they are not standalone binaries. The 169,280,076-byte staged development
runtime, caches and transient logs remain local. Full runtime distribution,
dependency licence/source packaging and fresh-machine deployment remain
unvalidated and are not claimed by this checkpoint.

On the verified machine, restore the frontend to
`build\windows-pulseview\pulseview.exe` and the test executable to
`build\windows-pulseview\test\pulseview-test.exe`, then use the existing runtime
staging script. Alternatively build the pinned sources with the verified
toolchain. Do not clean, change toolchain versions or flash hardware merely
to restore this checkpoint.

The original XIAO SAMD21 generator is stored separately in its private repository
with firmware ELF/BIN and hash-backed build evidence. Access requires the user's
GitHub permission. Eee PC/Debian testing is postponed until Windows completion.
