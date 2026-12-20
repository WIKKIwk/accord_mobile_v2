# Queue latency client probe

Use with the ERP `tools/benchmarks/queue_profile/e2e.patch` in disposable
source copies. Keep both patches out of shipping builds. The ERP assigns
a numeric peer in the ready frame only. Every subscriber still uses local
window ID 1, preserving prepared-frame sharing.

1. Apply `socket.patch` at the root of a clean V2 copy and copy
   `probe.dart.txt` to `test/queue_profile/probe.dart`. The template extension
   keeps the benchmark out of normal test discovery and analysis.
2. In that test directory create five files named `client0_test.dart` through
   `client4_test.dart`. Each imports `'probe.dart'` and defines `void main()`
   calling, respectively, `workerMain()`, `adminMain()`, `fanMain(1)`,
   `fanMain(2)` or `fanMain(3)`.
3. Use only an isolated ERP fixture at 127.0.0.1 port 18932 with a disposable
   PostgreSQL clone. This benchmark **writes** opening WIP Start and Cancel
   Start actions. Set `QUEUE_PROFILE_DIR` to a private directory with a
   `config` JSON file containing clone tokens `worker`, `admin`, worker `ref`,
   apparatus `app`, pending order `id`, `search`, `qr_payload` and
   `progress_batch_id`. Never commit the directory or raw logs.
4. Write the absolute path of a new wave directory to `current`. In the
   wave directory set `n` to 22 and `count` to 333. Run
   `flutter test --no-pub --concurrency=5 test/queue_profile` with a private
   barrier driver following the ERP e2e.md protocol. Wait for worker, admin and fan1–3 before creating `go0`.
   For each i wait for `http<i>`, `ui<i>`, `fan1_<i>` through `fan3_<i>`
   and the committed state before the next go signal. Create `done` after
   i=21 or `abort` on failure.

Each fan row records decoded event time, model apply time, re-encoded JSON
size, revision, peer, Dart WebSocket string time, decoded JSON time and
the time after counting bytes. Byte counting happens after model apply.
The widget row inserts a post-pump timestamp before peer. Timestamps use
Unix microseconds on the same machine. The string callback includes any
earlier WebSocket inflation and Dart scheduling. Only one headless widget
is pumped. All 1,000 subscriptions apply the actual V2 page reducer.

## Client-only measurements

Use this variant with a stock ERP release and the private loopback setup
above. In the disposable V2 copy, apply the following **before** copying
the template into the test directory.

```sh
git apply tool/benchmarks/queue_profile/socket.patch
git apply tool/benchmarks/queue_profile/client.patch
```

Skip the server patch. Numeric IDs are unique within each client process.
The two patches are confined to the benchmark copy. A ninth field on each
fan row captures the time when the JSON decoder returned its Future. The
widget row has the same extra field at the end. Files `loop0` through
`loop3` hold pairs of wall-clock microseconds and monotonic intervals
between consecutive timer callbacks. Group 0 is the headless admin.

Set `QUEUE_PROFILE_BYTES=skip` to disable re-encoding after application.
Record `skip` or `count` in the wave's `bytes` file. Optional files
`count1`, `count2`, `count3` override the default group sizes and must
sum to 999. The extra admin brings the total to 1,000.

The barrier driver must record successful Flutter output in `flutter.log`
and write `results` with the following fields.

- `connections` contains the established loopback counts before and after
  the measured actions, while the subscriptions are still open.
- `commits`, `notify` and `kinds` use the ERP e2e.py layout. For all 22
  actions record the queue row's PostgreSQL commit time, the pair of
  listener and state-verification times in Unix microseconds and the
  notification kind. Check the alternating state before the next action.
- `cpu` contains user plus system CPU seconds over actions 2–21, ordered
  by admin then client groups 1–3. The readiness files contain the PIDs.

Run `python3 tool/benchmarks/queue_profile/client_metrics.py <wave> ...`
after the clients exit. Keep raw files private. The output contains only
aggregate statistics and group sizes.

## Paired WebSocket fan-out profile

For the paired setup, use the ERP queue profiler's `fanout.patch` in a
disposable ERP build. In the V2 copy follow the client-only steps above
and apply `peers.patch` after `client.patch` before copying the template.
Keep `QUEUE_PROFILE_BYTES=skip`. The same V2 setup can run against stock
ERP as a control.

The `peers0` through `peers3` files map isolate-local IDs to numeric ERP
connection IDs. The probe reads the server ID once from the ready frame.
The page window ID stays the same across subscribers. A control wave
writes four empty arrays. The paired analyzer matches each revision and
connection exactly once. Run it after the clients exit.
