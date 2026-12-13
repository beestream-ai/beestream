# Apache Fluss: the lake tiering writer

**Not usable yet.** Fluss tiers its log into Iceberg or Paimon, and the Parquet writer is 52-86% of a tiering round
(measured on an i9-13900K). A cuDF writer wrote 512 MB of Arrow as ZSTD Parquet in 224 ms, against 3,160 ms for
Paimon's writer and 7,308 ms for Iceberg's, on an RTX 4090
([discussion #5227](https://github.com/apache/fluss/discussions/5227)).

What it needs first is a device-neutral hook in Fluss for the record-batch writer, proposed in
[apache/fluss#5223](https://github.com/apache/fluss/pull/5223) and
[#5226](https://github.com/apache/fluss/issues/5226). The GPU writer is one implementation of that hook and is not
public until the hook is settled, so there is no image and no AWS run.

To follow or help: comment on #5226 with your tiering setup (table sizes, lake format, how much of a round is the
write).
