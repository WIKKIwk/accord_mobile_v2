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
