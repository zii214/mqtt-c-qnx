# MQTT-C for QNX 8.0

A port of [MQTT-C](https://github.com/LiamBindle/MQTT-C) **1.1.7** — a small,
dependency-light MQTT client library in C — to **QNX 8.0** (x86_64), built
with `qcc` from the QNX SDP 8.0 and verified running inside a QNX 8.0 QEMU
guest.

**Who this is for:** embedded and automotive/industrial developers on QNX who
need MQTT telemetry (publish/subscribe) without pulling in a heavyweight
stack. MQTT-C depends only on libc + libsocket on QNX, which makes it a good
fit for size- and certification-conscious QNX targets.

Submitted to the **QNX Global Hackathon** (Open-Source Contribution & Ports
track). This is a new repository created for the hackathon; it is **not a
fork** — upstream is referenced by URL and fetched at build time, and the QNX
changes live here as a patch plus build files.

- Upstream: https://github.com/LiamBindle/MQTT-C (pinned commit
  `102e59c14dd0e01770b357a462bd462c83de62e2`, v1.1.7)
- Target: QNX 8.0.0, x86_64 (QEMU guest, 256 MB RAM, TCG emulation)
- Toolchain: QNX SDP 8.0, `qcc` GCC 12.2.0, target `gcc_ntox86_64`
- Host: Ubuntu 24.04 x86_64, CMake + Make

## What the port consists of

MQTT-C is already portable C with a POSIX platform layer, so the port is
deliberately small — one patch and a CMake toolchain file:

1. **`patches/0001-qnx-include-sys-socket-h-in-unix-pal.patch`** (1 line).
   `mqtt_pal_sendall()` / `mqtt_pal_recvall()` in `src/mqtt_pal.c` call
   `send()` / `recv()`, but the UNIX branch of `include/mqtt_pal.h` included
   only `<arpa/inet.h>` and `<pthread.h>`. On glibc Linux the socket
   declarations arrive transitively; under `qcc`/QNX 8.0 they do not, and the
   first build warned `implicit declaration of function 'send'/'recv'`. The
   fix adds `#include <sys/socket.h>` — POSIX-correct and a no-op on
   Linux/macOS.
2. **`qnx/qnx-x86_64.cmake`** — CMake toolchain file for `qcc`. Two QNX
   specifics matter here: the sysroot is `$QNX_TARGET` from the SDP, and
   **socket APIs live in `libsocket`, not libc**, so the toolchain adds
   `-lsocket` to the link (upstream links nothing extra on non-Windows).
3. **`qnx/build.sh`** — one-command build: clone upstream at the pinned
   commit, apply the patch, cross-compile library + examples.

No MQTT-C protocol code was changed. TLS is off (upstream default), so the
port has no OpenSSL dependency; see "Notes" below.

## Build

Prerequisites: QNX SDP 8.0 installed (free via QNX Everywhere), plus `cmake`,
`make`, `git`, `patch` on the host.

```sh
source /path/to/qnx800/qnxsdp-env.sh
./qnx/build.sh
```

This produces, under `build-qnx/cmake-build/`:

| Artifact | Format |
|---|---|
| `libmqttc.a` | QNX x86-64 static library |
| `simple_publisher` | elf64-x86-64 QNX executable |
| `simple_subscriber` | elf64-x86-64 QNX executable |
| `reconnect_subscriber` | elf64-x86-64 QNX executable |

Build evidence (zero warnings/errors): [`evidence/BUILD-LOG.txt`](evidence/BUILD-LOG.txt).

## Run on QNX 8.0 (QEMU)

The examples take `broker-address port topic` as arguments. Verified setup:
a minimal QNX 8.0 image built with `mkqnximage` (256 MB RAM) running under
QEMU user networking, an MQTT broker (Mosquitto) on the host, reachable from
the guest at the user-net gateway `10.0.2.2`, binaries copied into the guest
over SSH.

In the guest:

```sh
# terminal 1 — subscriber
./simple_subscriber 10.0.2.2 1883 qnx/telemetry/datetime

# terminal 2 — publisher (publishes the guest clock on each ENTER)
printf '\n\n\n' | ./simple_publisher 10.0.2.2 1883 qnx/telemetry/datetime
```

Full captured run — guest boot identity, SSH session, subscriber receiving
the publisher's messages through the broker — is in
[`evidence/RUNTIME-TEST-LOG.md`](evidence/RUNTIME-TEST-LOG.md).

## Evidence of QNX usage

- Cross-compiled with the SDP 8.0 `qcc` toolchain (`gcc_ntox86_64`) against
  the QNX sysroot; the patch exists precisely because of a QNX header
  difference, and the link uses QNX's `libsocket`.
- Executed on a real QNX 8.0.0 kernel in QEMU (`uname` output in the runtime
  log), talking MQTT over TCP to a broker — not a host-side simulation.

## Notes

- Version pinned to upstream 1.1.7. MQTT-C has had CVE fixes in later
  releases; this port keeps TLS disabled (no TLS dependencies) and is meant
  for trusted-network telemetry. Rebase the one-line patch onto a newer
  upstream before production use.
- aarch64le (`gcc_ntoaarch64le`) is available in the SDP but was not part of
  this submission's verified target; x86_64/QEMU is the verified path.

## License

MIT. Port files in this repo: see [`LICENSE`](LICENSE). MQTT-C upstream is
MIT (Copyright © 2018 Liam Bindle).
