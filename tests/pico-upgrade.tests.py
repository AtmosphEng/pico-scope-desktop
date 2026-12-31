import shlex
import struct
import subprocess
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parent.parent
firmware = root / "firmware" / "pico_sdk_sigrok"
driver = root / "build" / "sources" / "libsigrok" / "src" / "hardware" / "raspberrypi-pico"


def verify_rp2040_uf2(data, binary):
    if not data or len(data) % 512:
        raise ValueError("UF2 length must contain complete 512-byte blocks")
    blocks = len(data) // 512
    if blocks != (len(binary) + 255) // 256:
        raise ValueError("UF2 block count does not match the BIN")
    payload = bytearray()
    for number in range(blocks):
        offset = number * 512
        magic0, magic1, flags, address, size, index, count, family = struct.unpack_from(
            "<8I", data, offset
        )
        end_magic = struct.unpack_from("<I", data, offset + 508)[0]
        if (magic0, magic1, end_magic) != (0x0A324655, 0x9E5D5157, 0x0AB16F30):
            raise ValueError("UF2 magic is invalid")
        if flags != 0x2000 or family != 0xE48BFF56:
            raise ValueError("UF2 family/flags must specify RP2040 flash")
        if size != 256 or address != 0x10000000 + number * 256:
            raise ValueError("UF2 payload size/flash address is invalid")
        if index != number or count != blocks:
            raise ValueError("UF2 block numbering is invalid")
        payload.extend(data[offset + 32:offset + 32 + size])
    if payload[:len(binary)] != binary or any(payload[len(binary):]):
        raise ValueError("UF2 payload/padding differs from the BIN")
    return blocks


for bits in (7, 12):
    build = root / "build" / f"pico-{bits}bit"
    data = (build / "pico_sdk_sigrok.uf2").read_bytes()
    binary = (build / "pico_sdk_sigrok.bin").read_bytes()
    blocks = verify_rp2040_uf2(data, binary)
    print(f"PASS {bits}-bit RP2040 UF2: {blocks} blocks, exact BIN payload")

for name, diagnostic, offset, value in (
    ("truncated image", "length", None, None),
    ("wrong board family", "family", 28, 0xE48BFF59),
    ("duplicate block number", "numbering", 20, 1),
    ("corrupt flash payload", "payload/padding", 32, None),
):
    damaged = bytearray(data)
    if offset is None:
        damaged.pop()
    elif value is None:
        damaged[offset] ^= 1
    else:
        struct.pack_into("<I", damaged, offset, value)
    try:
        verify_rp2040_uf2(damaged, binary)
    except ValueError as error:
        if diagnostic not in str(error):
            raise
    else:
        raise SystemExit(f"FAIL {name}: invalid UF2 accepted")
    print(f"PASS {name} rejected")

manager = (firmware / "sr_device.c").read_text()
manager = manager[manager.index("// reset as part of init"):]
api = (driver / "api.c").read_text()
start = api.index("/* Expected ID response is SRPICO")
identify = api[start:api.index("sdi = g_malloc0", start)]
start = api.index("if (((num_a == 0) && (num_d == 0))")
identify += api[start:api.index("/* The number of bytes", start)]
protocol = (driver / "protocol.c").read_text()
start = protocol.index("SR_PRIV int raspberrypi_pico_get_dev_cfg(")
configuration = protocol[start:protocol.index("\n}\n", start) + 3]
limits = "\n".join(
    line for line in (driver / "protocol.h").read_text().splitlines()
    if line.startswith(("#define MAX_ANALOG_CHANNELS", "#define MAX_DIGITAL_CHANNELS"))
)

prefix = r"""
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <glib.h>
#include "sr_device.h"
#define SR_PRIV
#define SR_OK 0
#define SR_ERR -1
#define sr_dbg(...) ((void)0)
#define sr_err(...) fprintf(stderr, __VA_ARGS__)
int Dprintf(const char *format, ...) { (void)format; return 0; }
static void sleep_ms(uint32_t milliseconds) { (void)milliseconds; abort(); }
static void rom_reset_usb_boot(uint32_t mask, uint32_t disable)
{ (void)mask; (void)disable; abort(); }
struct dev_context {
    uint8_t a_size;
    uint16_t num_a_channels, num_d_channels, bytes_per_slice;
    uint32_t a_chan_mask, d_chan_mask;
    float a_scale[8], a_offset[8];
};
struct sr_serial_dev_inst { sr_device_t *firmware; const char *metadata_override; };
struct sr_dev_inst { struct dev_context *priv; struct sr_serial_dev_inst *conn; };
static int query(sr_device_t *device, const char *command)
{
    int result = 0;
    for (; *command; ++command)
        result = process_char(device, *command);
    return result;
}
static int send_serial_w_resp(struct sr_serial_dev_inst *serial,
    char *command, char *response, int capacity)
{
    assert(query(serial->firmware, command) == 1);
    const char *value = serial->metadata_override ? serial->metadata_override : serial->firmware->rspstr;
    size_t length = strlen(value);
    assert(length < (size_t)capacity);
    memcpy(response, value, length + 1);
    return (int)length;
}
static struct dev_context *identify_device(char *buf, int num_read)
{
    uint8_t a_size, num_a, num_d;
    struct dev_context *devc;
"""
suffix = r"""
    return devc;
}
"""
main = r"""
int main(int argc, char **argv)
{
    assert(argc == 2);
    int scenario = atoi(argv[1]);
    sr_device_t device = {0};
    init(&device);
    assert(query(&device, "i\n") == 1);
    char identifier[20];
    strcpy(identifier, device.rspstr);
    struct dev_context *layout = identify_device(identifier, strlen(identifier));
    assert(layout != NULL);
    assert(layout->num_a_channels == 3 && layout->num_d_channels == 21);
    const char *invalid[] = {"bad", "abcx0", "806xnan", "0x0", "2147483648x0"};
    struct sr_serial_dev_inst serial = {&device, scenario ? invalid[scenario - 1] : NULL};
    struct sr_dev_inst instrument = {layout, &serial};
    int result = raspberrypi_pico_get_dev_cfg(&instrument);
    if (scenario) {
#if SIGROK_ADC_BITS == 12
        assert(result == SR_ERR);
#else
        assert(result == SR_OK);
        assert(layout->a_scale[0] > 0.025699f && layout->a_scale[0] < 0.025701f);
#endif
        g_free(layout);
        return 0;
    }
    assert(result == SR_OK);
    assert(query(&device, "nA2\n") == 1);
    assert(strcmp(device.rspstr, "ADC2_GP28") == 0);
    assert(query(&device, "R200000\n") == 1);
    assert(query(&device, "L20000\n") == 1);
    assert(query(&device, "A100\n") == 1);
    assert(query(&device, "A101\n") == 1);
    assert(query(&device, "F\n") == 0);
    assert(device.state == STARTED && !device.cont);
    assert(device.sample_rate == 200000 && device.num_samples == 20000);
    assert(device.a_chan_cnt == 2 && device.a_mask == 3 && device.d_mask == 0);
    for (int i = 0; i < layout->num_a_channels; ++i) {
#if SIGROK_ADC_BITS == 12
        assert(layout->a_scale[i] > 0.0008059f && layout->a_scale[i] < 0.0008061f);
#else
        assert(layout->a_scale[i] > 0.025699f && layout->a_scale[i] < 0.025701f);
#endif
        assert(layout->a_offset[i] == 0.0f);
    }
    uint32_t a_enabled = device.a_chan_cnt;
"""
start = api.index("devc->bytes_per_slice = (a_enabled * devc->a_size);")
slice_size = api[start:api.index("\n", start)]
ending = r"""
#if SIGROK_ADC_BITS == 12
    assert(layout->bytes_per_slice == 4);
    assert(layout->bytes_per_slice * device.sample_rate == 800000);
#else
    assert(layout->bytes_per_slice == 2);
    assert(layout->bytes_per_slice * device.sample_rate == 400000);
#endif
    g_free(layout);
    return 0;
}
"""
# The driver uses devc as the context variable in the extracted slice-size calculation.
slice_size = slice_size.replace("devc->", "layout->")
flags = shlex.split(subprocess.check_output(
    ["pkg-config", "--cflags", "--libs", "glib-2.0"], text=True, timeout=30
))
with tempfile.TemporaryDirectory(prefix="pico-upgrade-tests-") as directory:
    directory = Path(directory)
    source = directory / "pico-upgrade.c"
    source.write_text(
        limits + "\n" + prefix + identify + suffix + manager + configuration
        + main + slice_size + "\n" + ending
    )
    for bits in (7, 12):
        executable = directory / f"pico-upgrade-{bits}.exe"
        subprocess.run(
            ["gcc", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror",
             "-Wno-unused-value", "-Wno-char-subscripts",
             "-DPICO_MODE=0", f"-DSIGROK_ADC_BITS={bits}",
             "-I", str(firmware), str(source), "-o", str(executable), *flags],
            check=True, timeout=30,
        )
        subprocess.run([str(executable), "0"], check=True, timeout=3)
        print(f"PASS {bits}-bit firmware/driver ID, scale and two-channel 200 kS/s configuration")
        for scenario in range(1, 6 if bits == 12 else 2):
            subprocess.run([str(executable), str(scenario)], check=True, timeout=3)
            print(f"PASS {bits}-bit metadata error-path scenario {scenario}")
