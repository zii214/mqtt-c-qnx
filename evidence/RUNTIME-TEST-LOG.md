# MQTT-C on QNX 8.0 — Runtime Test Log

- **Date:** 2026-12-12, 06:44–06:47 UTC (13:44–13:47 WIB)
- **Verdict: PASS** — publisher and both subscribers ran inside the QNX guest
  and exchanged messages through a real MQTT broker.
- **Target:** QNX 8.0.0 x86_64, minimal image built with `mkqnximage`
  (256 MB RAM), QEMU 8.2.2 TCG emulation, user networking
  (`hostfwd=tcp::2222-:22` for SSH).
- **Broker:** Mosquitto 2.0.18 on the host, reached from the guest at the
  QEMU user-net gateway `10.0.2.2:1883` (guest has no direct internet).
- **Binaries:** `simple_publisher`, `simple_subscriber`,
  `reconnect_subscriber` cross-compiled 2026-12-10 with SDP 8.0 `qcc`
  (GCC 12.2.0, `gcc_ntox86_64`), copied into the guest over SSH to
  `/data/mqtt-test/`.
- **Topic:** `qnx/telemetry/datetime`

## Notes from the first runs (kept for honesty)

1. First attempt: publisher connected and published 3 messages, exit 0, but
   the subscriber exited immediately — the examples wait on stdin
   ("Press CTRL-D to exit"), and under SSH with no tty stdin is at EOF.
   Fix: hold stdin open with a `sleep` pipe.
2. Second attempt: subscriber stayed up but its log was empty at capture
   time — C stdio full-buffering when stdout is a file. Fix: let stdin EOF
   end the subscriber naturally so it flushes on exit, then read the log.
3. Third run (below) is the clean pass. No library code changes were needed;
   both issues were test-harness artifacts of the upstream examples.

Guest SSH note: the stock image's sshd needs two workarounds under TCG
(ed25519-only host key config; delayed sshd restarts because very early
connections can kill the master). First successful SSH login this session
was ~24 minutes after boot; see the project INSTALL-LOG for details.

## Clean run — guest session transcript (verbatim)

```
=== guest identity ===
QNX noname 8.0.0 2026/10/30-09:10:05EDT x86pc x86_64
uid=0(root) gid=0(root) groups=0(root)
Sat Dec 12 06:46:35 UTC 2026
=== start subscriber (stdin held 12s, then EOF exit+flush) ===
=== run publisher: 3 messages ===
./simple_publisher is ready to begin publishing the time.
Press ENTER to publish the current time.
Press CTRL-D (or any other key) to exit.

./simple_publisher published : "The time is 2026-12-12 06:46:38"./simple_publisher published : "The time is 2026-12-12 06:46:38"./simple_publisher published : "The time is 2026-12-12 06:46:38"
./simple_publisher disconnecting from 10.0.2.2
publisher exit: 0
=== subscriber log ===
./simple_subscriber listening for 'qnx/telemetry/datetime' messages.
Press CTRL-D to exit.

Received publish('qnx/telemetry/datetime'): The time is 2026-12-12 06:46:38
Received publish('qnx/telemetry/datetime'): The time is 2026-12-12 06:46:38
Received publish('qnx/telemetry/datetime'): The time is 2026-12-12 06:46:38

./simple_subscriber disconnecting from 10.0.2.2
=== reconnect_subscriber smoke ===
./simple_publisher is ready to begin publishing the time.
Press ENTER to publish the current time.
Press CTRL-D (or any other key) to exit.

./simple_publisher published : "The time is 2026-12-12 06:46:54"./simple_publisher published : "The time is 2026-12-12 06:46:54"
./simple_publisher disconnecting from 10.0.2.2
publisher2 exit: 0
=== reconnect log ===
./reconnect_subscriber listening for 'qnx/telemetry/datetime' messages.
Press ENTER to inject an error.
Press CTRL-D to exit.

Received publish('qnx/telemetry/datetime'): The time is 2026-12-12 06:46:54
Received publish('qnx/telemetry/datetime'): The time is 2026-12-12 06:46:54

./reconnect_subscriber disconnecting from 10.0.2.2
=== done ===
Sat Dec 12 06:47:07 UTC 2026
```

## Broker-side corroboration (Mosquitto log excerpt)

Guest clients appear via QEMU user-net as 127.0.0.1 connections; PUBLISH
routing on the test topic:

```
1797057991: New client connected from 127.0.0.1:57508 as auto-38ECCDE3-... (p2, c1, k400).
1797057995: New client connected from 127.0.0.1:57516 as auto-DE1C820D-... (p2, c1, k400).
1797057995: Received PUBLISH from auto-DE1C820D-... (d0, q0, r0, m0, 'qnx/telemetry/datetime', ... (32 bytes))
1797057995: Sending PUBLISH to auto-38ECCDE3-... (d0, q0, r0, m0, 'qnx/telemetry/datetime', ... (32 bytes))
... (3 publishes routed to the subscriber; same pattern for the reconnect run)
```

## Result

- `simple_publisher`: connected to broker from inside QNX, published 5
  messages across two runs, clean disconnect, exit 0.
- `simple_subscriber`: received all 3 messages, payload intact.
- `reconnect_subscriber`: received both messages, payload intact.
- No crashes, no library errors (`client.error` stayed `MQTT_OK`).
