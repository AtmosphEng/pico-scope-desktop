# Pico Scope Desktop

Integration project for a dual-channel Pico oscilloscope and logic analyser
using sigrok-pico firmware and the C++/Qt PulseView desktop application.

## Targets and scope

- Windows x64.
- Debian 12 i386, with a lightweight desktop, on an Asus Eee PC 1000H.
- Required: dual-channel analog acquisition and logic analysis.
- Optional: external triggering, only if it does not delay core functionality.
- Windows 32-bit is out of scope.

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
also required; its revision and dependencies will be selected during step5.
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
   configured. Initial integration commit and push require the user's approval.
5. **step5:** Pending compatibility verification for both targets.

## Verification plan

Before building, verify the selected CLI, exact executable, compiler/toolchain,
SDK and dependency versions for the active target. Preserve incremental build
state; do not clean or update dependencies without an agreed reason.

First verify driver compatibility and build reproducibility, then test:

- Two analog channels capturing known, safely conditioned signals.
- Logic acquisition and representative protocol decoding.
- Disconnect/reconnect recovery and bounded memory usage.
- Responsiveness at the Eee PC's 1024x600 display resolution.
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
