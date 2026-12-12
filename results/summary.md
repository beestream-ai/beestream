| Engine | Workload | GPU (instance) | GPU | Engine on the same host | Xeon 6 `m8id.8xlarge` | Faster vs Xeon 6 | Cheaper per run vs Xeon 6 |
|---|---|---|---|---|---|---|---|
| iceberg | tpcds-sf100-store_sales-ss_dv-sorted-compaction | L40S (`g6e.4xlarge`) | 27.591 s | 180.33 s (6.54x) | 81.537 s | **2.96x** | **2.06x** (2.443 vs 5.024 cents) |
| iceberg | tpcds-sf100-store_sales-ss_eq-eq-delete-removal | L40S (`g6e.4xlarge`) | 0.477 s | 155.949 s (326.94x) | 76.538 s | **160.46x** | **111.67x** (0.042 vs 4.716 cents) |
| iceberg | tpcds-sf100-store_sales-ss_eq-sorted-compaction | L40S (`g6e.4xlarge`) | 27.038 s | 179.691 s (6.65x) | 82.562 s | **3.05x** | **2.13x** (2.394 vs 5.087 cents) |
| iceberg | tpcds-sf100-store_sales-ss_pos-sorted-compaction | L40S (`g6e.4xlarge`) | 25.952 s | 169.779 s (6.54x) | 77.421 s | **2.98x** | **2.08x** (2.297 vs 4.77 cents) |

All answers equal to the engine's own.
