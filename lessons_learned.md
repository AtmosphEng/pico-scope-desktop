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
