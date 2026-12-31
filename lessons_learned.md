# Lessons learned

## 2026-12-30: Review analogue resolution before selecting acquisition firmware

### User observation

> "Why did you allow 7 bits for an oscilloscope app?"
>
> "The Pico is capable of 12 bits."

The user challenged accepting only 7-bit analogue quantisation when the RP2040
provides 12-bit ADC conversions. Accepting the 7-bit firmware limitation was the
assistant's choice, not the user's. Responsibility for that inadequately
reviewed decision lies with the assistant. The assistant should have highlighted
this limitation and agreed the required measurement performance before accepting
unchanged firmware as the acquisition solution.

### Verified project limitation

- The current firmware reduces ADC samples to 8 bits in the
  [ADC FIFO configuration](firmware/pico_sdk_sigrok/pico_sdk_sigrok.c), then
  shifts them right again in `send_slices_analog` to transmit 7 sample bits.
  The top transmitted bit is a protocol marker.
- This leaves 128 codes rather than the ADC's 4,096 codes: approximately
  26 mV per step across the nominal 3.3 V input range.
- Windows and PulseView do not impose this 7-bit restriction. Floating-point
  capture storage cannot recover the discarded sample bits.
- Passed acquisition, waveform timing and recovery milestones do not establish
  acceptable analogue resolution, accuracy, noise or bandwidth.

### Lessons and corrective priority

1. Establish and obtain approval for analogue resolution and measurement
   requirements before choosing firmware or declaring instrument suitability.
2. Report quantisation limits prominently; do not bury them in documentation
   or rely on a general "GO with caveats" label.
3. Assess preserving all 12 ADC bits before optional triggering or polishing.
   The driver supports multi-byte analogue samples, but firmware acquisition,
   buffers, encoding, scaling and throughput require changes and validation.
4. Distinguish nominal ADC bit depth, transmitted sample resolution and
   effective measurement accuracy. Retaining 12 bits is not certification of
   12-bit accuracy.
5. Do not justify a design using isolated competitor examples or unsupported
   market percentages. Commercial 8-bit models exist, but no verified native
   7-bit oscilloscope precedent justified the assistant's 7-bit choice. The identified
   8-bit examples were a minimum, not a worldwide count; the estimated total
   number of models was not a census and cannot establish their market share.

### Market context: documented examples, not market share

As reviewed on 2026-12-30, at least 11 distinct commercial 8-bit model numbers
were documented:

| Series/model | Model numbers | Count | Source |
| --- | --- | --- | --- |
| Tektronix TBS1000C | TBS1052C, TBS1072C, TBS1102C, TBS1202C | 4 | [Manufacturer specifications](https://www.tek.com/en/products/oscilloscopes/tbs1000-2-channel-digital-storage-oscilloscope/tbs1072c-oscilloscope-70mhz-2channels) |
| Tektronix TBS2000B | TBS2072B, TBS2074B, TBS2102B, TBS2104B, TBS2202B, TBS2204B | 6 | [Manufacturer datasheet](https://www.tek.com/en/datasheet/digital-storage-oscilloscope-tbs2000b-series-datasheet) |
| Rigol DS1054Z | DS1054Z | 1 | [Datasheet mirror](https://www.manualshelf.com/manual/rigol/ds1054z-z/data-sheet-english/page-7.html) |

These are documented model specifications, not confirmation of retailer stock
or a complete current-market inventory. They establish that 10 bits is not a
universal minimum, but do not establish how prevalent 8-bit models are.
No verified worldwide percentage was found, either by model count or units sold.
References to approximately 7 effective bits (ENOB) are not evidence of a native
7-bit acquisition format.

The assistant also gave an unverified planning estimate of approximately 500
currently marketed digital oscilloscope models worldwide, with a broad range of
300-800 and low confidence (40%). The intended scope included benchtop, handheld
and USB/PC instruments by distinct model number, excluding bundles and
discontinued products. This was not a counted catalogue or a sourced market
total; do not treat it as an established fact or use the 11-example minimum to
calculate an 8-bit percentage.

None of this market context justifies discarding five available ADC bits in this
project. Measurement requirements and verified performance must drive that
decision.

No higher-resolution firmware change or new performance acceptance is recorded
by this lesson.

## 2026-12-31: Use a clear hardware and desktop verification workflow

The assistant used an unsuitable metadata reader, did not confirm a successful
desktop launch and gave confusing power-stage instructions. These were
assistant execution mistakes. At the earlier step3 pause, the 12-bit firmware
was flashed and its metadata verified, but no capture had been performed and
two-channel 200 kS/s operation remained untested. The later saved capture and
finite hardware result are recorded in
[12-bit step3](README.md#12-bit-step3-finite-dual-channel-hardware-capture).

### Verify framing and keep acceptance gates separate

- Pico metadata commands are newline-terminated, but their replies are not.
  Verify protocol framing before selecting a reader; use exact-byte reads for
  the known identification and scale replies rather than `ReadLine`.
- Successful flashing and metadata checks do not establish acquisition
  performance. Require a saved, validated capture before accepting the
  requested channel count, sample rate and sample count.

### Establish one hardware and desktop workflow

- For the existing safe three-wire setup, power Pico first, then XIAO.
  Disconnect XIAO first, then Pico. Disconnect both boards before changing
  wiring; do not connect their power pins together.
- Verify the actual connected devices before serial access. Use one supported
  desktop launch route and confirm a real PulseView window before reporting
  launch success. A completed launcher action or a headless version check is
  not proof of GUI readiness.

### Improve execution and reporting discipline

- Reuse recorded approvals when scope is unchanged, while respecting a later
  pause and native permission requirements. Ask again only for a changed scope
  or genuinely necessary readiness confirmation.
- Answer simple questions briefly and keep diagnostic work bounded. Measure
  response and tool timings before attributing delays; an observed gap before
  a reply does not by itself distinguish model processing from service queueing.
- Explicitly own assistant execution mistakes, report incomplete gates honestly
  and resume from verified results rather than repeating completed work.

### Computer-use failures: separate usage corrections from engine faults

- Foreground keyboard delivery failed with `no_viable_candidate` and
  `foreground activation preflight could not be verified`. Opening the
  sample-count selector, scrolling its list and clicking the visible
  `2 M samples` row succeeded; the displayed value was independently verified.
  Prefer this background-safe route over repeated per-key focus transitions.
- Discover owned windows using the grouped app inventory, then bind the actual
  popup. Main-window accessibility observations omitted the open channel popup
  and the capture-error dialog; reading those windows directly succeeded.
- Native `Save File` accessibility reads stalled even at minimal tree depth.
  The user could save the existing capture manually. This remains an unresolved
  engine/application accessibility interaction, not a verified firmware fault.
  Do not repeatedly invoke Save after an uncertain result: first discover
  whether the dialog already opened.
- The restricted JavaScript runtime rejects `new Date()` without arguments.
  That was an assistant API-usage error, corrected by using the supported
  `Date.now()` for action timestamps; it is separate from native UI failures.
- A successful workflow alternative is not proof that the underlying engine
  has been fixed. The installed preview plugin contains compiled binaries, not
  editable engine implementation. No confirmed engine repair was identified;
  do not patch binaries, bypass safeguards or claim an unverified update fixes
  these failures.
- Keep acquisition errors separate from automation errors. The single step4
  Run attempt reported `Capture failed generic/unspecified error`; retained
  step3 traces must not be presented as a successful new streaming capture.
