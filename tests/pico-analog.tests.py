import subprocess
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parent.parent
firmware = root / "firmware" / "pico_sdk_sigrok"
text = (firmware / "pico_sdk_sigrok.c").read_text()
start = text.index("void send_slice_init(")
initialise = text[start:text.index("// This is an optimized transmit", start)]
start = text.index("void send_slices_analog(")
sender = text[start:text.index("} // send_slices_analog", start) + 1]
protocol = (
    root / "build" / "sources" / "libsigrok" / "src" / "hardware"
    / "raspberrypi-pico" / "protocol.c"
).read_text()
start = protocol.index("/* Each analog value is one or more 7 bit values */")
decoder = protocol[start:protocol.index("devc->cbuf_wrptr++;", start)]

prefix = r"""
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "sr_device.h"
#define sr_spew(...) ((void)0)
static uint32_t rxbufdidx, rxbufaidx, txbufidx, rlecnt, samp_remain, bytecnt, cval;
static uint8_t txbuf[TX_BUF_SIZE], encoded[4096 * 3 * 2];
static uint32_t encoded_size;
static uint32_t writer_calls, last_write_size;
static void check_tx_buf(uint16_t count)
{
    if (txbufidx < count)
        return;
    assert(txbufidx <= sizeof(txbuf));
    assert(encoded_size + txbufidx <= sizeof(encoded));
    memcpy(encoded + encoded_size, txbuf, txbufidx);
    writer_calls++;
    last_write_size = txbufidx;
    encoded_size += txbufidx;
    bytecnt += txbufidx;
    txbufidx = 0;
}
static uint32_t get_cval(uint8_t *buffer)
{
    (void)buffer;
    abort();
}
static void tx_d_samp(sr_device_t *device, uint32_t value)
{
    (void)device; (void)value;
    abort();
}
"""
decoder_prefix = r"""
struct decoder_context {
    uint8_t *buffer;
    uint32_t ser_rdptr, cbuf_wrptr, a_chan_mask;
    int num_a_channels, a_size;
    float *a_data_bufs[3], a_scale[3], a_offset[3], a_last[3];
};
static void decode_sample(struct decoder_context *devc)
{
    int i;
    uint32_t tmp32;
"""
suffix = r"""
}
static uint16_t expected_sample(uint32_t index, uint32_t channel)
{
    return (index + channel * 127) & 4095;
}
int main(int argc, char **argv)
{
    assert(argc == 2);
    int scenario = atoi(argv[1]);
    uint32_t channels = scenario == 1 || scenario == 4 ? 2 : 3;
    uint32_t count = scenario == 4 ? 20 : scenario == 3 ? 360 : 4096;
    sr_analog_sample_t samples[4096 * 3];
    static float decoded[3][4096];
    sr_device_t device = {0};
    device.a_chan_cnt = channels;
    device.samples_per_half = 4096;
    device.cont = scenario == 2;
    device.scnt = scenario == 3 ? 40 : 0;
    device.num_samples = device.scnt + count;
    const uint32_t sample_limit = device.num_samples;
    for (uint32_t index = 0; index < 4096; ++index) {
        for (uint32_t channel = 0; channel < channels; ++channel) {
            uint16_t sample = expected_sample(index, channel);
#if SIGROK_ADC_BITS == 7
            sample >>= 4;
#endif
            samples[index * channels + channel] = sample;
        }
    }
    send_slices_analog(&device, NULL, (uint8_t *)samples);
    assert(device.scnt == sample_limit);
    assert(encoded_size == count * channels * sizeof(sr_analog_sample_t));
    assert(bytecnt == encoded_size);
    assert(txbufidx == 0);
    if (scenario == 4) {
        assert(writer_calls == 2);
#if SIGROK_ADC_BITS == 12
        assert(last_write_size == 16);
#else
        assert(last_write_size == 20);
#endif
    }
#if SIGROK_ADC_BITS == 12
    if (scenario == 1) {
        assert(writer_calls == 256);
        assert(last_write_size == 64);
    }
#endif
    struct decoder_context context = {0};
    context.buffer = encoded;
    context.num_a_channels = channels;
    context.a_chan_mask = (1U << channels) - 1;
    context.a_size = sizeof(sr_analog_sample_t);
    for (uint32_t channel = 0; channel < channels; ++channel) {
        context.a_data_bufs[channel] = decoded[channel];
        context.a_scale[channel] = 1.0f;
    }
    for (uint32_t index = 0; index < count; ++index) {
        context.cbuf_wrptr = index;
        decode_sample(&context);
        for (uint32_t channel = 0; channel < channels; ++channel) {
            uint16_t expected = expected_sample(index, channel);
#if SIGROK_ADC_BITS == 7
            expected >>= 5;
#endif
            assert(decoded[channel][index] == expected);
        }
    }
    assert(context.ser_rdptr == encoded_size);
    return 0;
}
"""
cases = (
    (1, "two channels, every ADC code, buffered USB output"),
    (2, "three channels, continuous capture and channel order"),
    (3, "three channels, clipped final DMA half-buffer"),
    (4, "two channels, short final write with byte-for-byte decode"),
)
with tempfile.TemporaryDirectory(prefix="pico-analog-tests-") as directory:
    directory = Path(directory)
    c_path = directory / "pico-analog.c"
    c_path.write_text(prefix + initialise + sender + decoder_prefix + decoder + suffix)
    for bits in (7, 12):
        exe_path = directory / f"pico-analog-{bits}.exe"
        subprocess.run(
            ["gcc", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror",
             "-Wno-unused-parameter", "-Wno-sign-compare",
             f"-DSIGROK_ADC_BITS={bits}", "-DPICO_MODE=0",
             "-I", str(firmware), str(c_path), "-o", str(exe_path)],
            check=True, timeout=30,
        )
        for scenario, name in cases:
            subprocess.run([str(exe_path), str(scenario)], check=True, timeout=3)
            print(f"PASS {bits}-bit {name}")
    cache = {}
    for line in (root / "build" / "pico-7bit" / "CMakeCache.txt").read_text().splitlines():
        if line.startswith(("PICO_SDK_PATH:", "PICO_TOOLCHAIN_PATH:")):
            key, value = line.split("=", 1)
            cache[key.split(":", 1)[0]] = value
    for option, value, diagnostic in (
        ("SIGROK_ADC_BITS", "8", "SIGROK_ADC_BITS must be 7 or 12"),
        ("SIGROK_PICO_MODE", "3", "SIGROK_PICO_MODE must be 0, 1 or 2"),
    ):
        result = subprocess.run(
            ["cmake", "-S", str(firmware), "-B", str(directory / option),
             "-G", "Ninja", f"-D{option}={value}",
             f"-DPICO_SDK_PATH={cache['PICO_SDK_PATH']}",
             f"-DPICO_TOOLCHAIN_PATH={cache['PICO_TOOLCHAIN_PATH']}",
             "-DPICO_BOARD=pico", "-DPICO_PLATFORM=rp2040",
             "-DPICO_NO_PICOTOOL=1"],
            capture_output=True, text=True, timeout=30,
        )
        if result.returncode == 0 or diagnostic not in result.stderr:
            raise SystemExit(
                f"FAIL invalid {option}: {result.stdout}\n{result.stderr}"
            )
        print(f"PASS invalid {option} rejected explicitly")
