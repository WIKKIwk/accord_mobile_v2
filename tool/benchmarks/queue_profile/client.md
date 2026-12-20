# V2 Dart queue profiling at 1,000 subscriptions

The number of subscriptions sharing a Flutter process materially affected
end-to-end latency. With 333 subscriptions per client process and byte
counting disabled, mean per-wave application p95 was **119.50 ms**.
Once Dart delivered a WebSocket string, the remaining decode, dispatch
and page update took 0.218 ms at p95 in the grouped clients.

## What the benchmark measures

The worker clock starts just before the V2 API call. Each subscriber stops
its clock after the page reducer returns. A headless admin also pumps one
widget. These local measurements represent one admin account with 1,000
subscriptions. They cannot predict frame rates or latency on 1,000 phones.

We used ERP release `16052939` from checkout `5e6ec8e4`, an isolated
PostgreSQL restore with 520 maps and migration 255, and a disposable copy
of V2 `2cd2c555` with the [client probe](README.md#client-only-measurements).
A worker alternated QR opening WIP Start and Cancel Start while one admin
and three client processes watched the same nine-order window on a
246-order queue. Each wave discarded the first pair and measured ten
pairs. All 30 Flutter test executions passed. The six waves verified
120,000 measured updates with consecutive revisions, correct alternating
states, final page agreement with HTTP, pending status and WIP waiting.

## Cost of the benchmark itself

Three groups of 333 plus the admin stayed connected throughout each wave.
Counting re-encodes the decoded JSON after each application. Although the
current subscriber's timestamp precedes that work, other subscribers in
the same process can wait for it.

| Wave | Count bytes | P95 applied, ms | Group CPU, s | P95 max timer overrun, ms |
|---|---|---:|---:|---:|
| 1 | Yes | 130.199 | 4.1211 | 51.107 |
| 2 | No | 119.276 | 3.9082 | 47.372 |
| 3 | No | 119.720 | 3.7526 | 45.473 |
| 4 | Yes | 122.727 | 4.0503 | 50.870 |

Mean p95 was 126.46 ms with counting, close to the previous 127.26 ms
WebSocket study. Omitting it reduced measured p95 by 6.97 ms and total
CPU time for the three groups by 6.25%. The shipping client never ran
that benchmark counter. Two observations per mode give limited precision.

In waves 2 and 3, grouped clients reached the WebSocket string callback
at 119.39 ms p95 from the worker call. JSON decoding through asyncMap
completion took 0.054 ms p95, followed by 0.056 ms for stream dispatch and
0.091 ms for the page update. These percentiles describe different samples
and cannot be added. The single admin measured 81.43 ms p95 to model
application and 6.63 ms p95 from application to the test widget pump.

## Holding total subscriptions constant

We disabled counting and swapped the 111 and 555 groups between waves 5
and 6. Each row below covers the same group size in both runs.

| Subscriptions per process | P95 applied, wave 5 / 6, ms | Mean p95 arrival spread, ms | Mean p95 max timer overrun, ms |
|---|---:|---:|---:|
| 111 | 94.69 / 89.13 | 25.24 | 15.82 |
| 333 | 118.52 / 114.86 | 60.93 | 45.31 |
| 555 | 141.09 / 137.46 | 83.99 | 69.00 |

Arrival spread measures the time between the first and last string callbacks
for one action in one process. A 2 ms periodic timer measures gaps using
a monotonic clock. For each action and process we take the largest gap
overlapping the interval from the worker call to the last application,
subtract 2 ms and floor at zero. Timer gaps include process scheduling.
They overlap other work and cannot be subtracted from application latency.

The larger groups consistently had wider arrival spreads and longer
timer gaps. This makes client scheduling a significant factor in this
load test. Time before the string callback also covers the transaction,
server processing, socket delivery and decompression. This probe cannot
separate those costs. The 100 ms target remains unmet for the balanced
1,000-subscription test.

[Aggregate data](client.json) follows execution order. Timing arrays
contain median, nearest-rank p95 and maximum in milliseconds. The
`sum_*` series sum elapsed spans per group per action and may overlap.
All six p95 values were recomputed from raw timestamps. The ERP trace
validator independently matched the four balanced waves.
