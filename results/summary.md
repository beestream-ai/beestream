| Engine | Workload | GPU (instance) | GPU time | CPU baseline (instance) | CPU time | Faster | Cost per run, GPU vs CPU | Cost reduction |
|---|---|---|---|---|---|---|---|---|
| flink | nearest-depot-20-20000000rows | A10G (`g5.2xlarge`) | 19.112 s | Xeon 6 (`m8id.8xlarge`) | 30.245 s | **1.58x** | 0.64 ¢ vs 1.86 ¢ | **65%** |
| flink | nearest-depot-20-20000000rows | A10G (`g5.4xlarge`) | 15.46 s | Xeon 6 (`m8id.8xlarge`) | 30.245 s | **1.96x** | 0.74 ¢ vs 1.86 ¢ | **60%** |
| flink | nearest-depot-20-20000000rows | L4 (`g6.2xlarge`) | 16.046 s | Xeon 6 (`m8id.8xlarge`) | 30.245 s | **1.88x** | 0.44 ¢ vs 1.86 ¢ | **77%** |
| flink | nearest-depot-20-20000000rows | L40S (`g6e.2xlarge`) | 15.623 s | Xeon 6 (`m8id.8xlarge`) | 30.245 s | **1.94x** | 0.97 ¢ vs 1.86 ¢ | **48%** |
| iceberg | tpcds-sf100-store_sales-ss_dv-sorted-compaction | L40S (`g6e.4xlarge`) | 27.591 s | Xeon 6 (`m8id.8xlarge`) | 81.537 s | **2.96x** | 2.44 ¢ vs 5.02 ¢ | **51%** |
| iceberg | tpcds-sf100-store_sales-ss_eq-eq-delete-removal | L40S (`g6e.4xlarge`) | 0.477 s | Xeon 6 (`m8id.8xlarge`) | 76.538 s | **160.46x** | 0.04 ¢ vs 4.72 ¢ | **99%** |
| iceberg | tpcds-sf100-store_sales-ss_eq-sorted-compaction | L40S (`g6e.4xlarge`) | 27.038 s | Xeon 6 (`m8id.8xlarge`) | 82.562 s | **3.05x** | 2.39 ¢ vs 5.09 ¢ | **53%** |
| iceberg | tpcds-sf100-store_sales-ss_pos-sorted-compaction | L40S (`g6e.4xlarge`) | 25.952 s | Xeon 6 (`m8id.8xlarge`) | 77.421 s | **2.98x** | 2.30 ¢ vs 4.77 ¢ | **52%** |
| jvector | graph-build-ada002-1m-1536d | L40S (`g6e.4xlarge`) | 13.5 s | AMD Zen 4 (`c7a.8xlarge`) | 70.6 s | **5.23x** | 1.20 ¢ vs 3.45 ¢ | **65%** |
| jvector | graph-build-bigann-1b-128d-50shards | L40S (`g6e.4xlarge`) | 12875.0 s | Graviton4 (`c8g.8xlarge`) | 35208.0 s | **2.73x** | $11.40 vs $13.32 | **14%** |
| jvector | graph-build-cohere-10m-1024d | L40S (`g6e.8xlarge`) | 151.0 s | AMD Zen 4 (`m7a.8xlarge`) | 530.2 s | **3.51x** | 20.15 ¢ vs 29.03 ¢ | **31%** |
| jvector | graph-build-cohere-1m-1024d | L40S (`g6e.4xlarge`) | 11.4 s | AMD Zen 4 (`c7a.8xlarge`) | 49.5 s | **4.34x** | 1.01 ¢ vs 2.42 ¢ | **58%** |
| jvector | graph-build-deep-1b-96d-50shards | L40S (`g6e.4xlarge`) | 7676.0 s | Graviton4 (`c8g.8xlarge`) | 31392.0 s | **4.09x** | $6.80 vs $11.88 | **43%** |
| jvector | graph-build-sift-1m-128d | L40S (`g6e.4xlarge`) | 8.6 s | Graviton4 (`c8g.8xlarge`) | 17.3 s | **2.01x** | 0.76 ¢ vs 0.66 ¢ | **-16%** |
| jvector | graph-build-text2image-1b-200d-50shards | L40S (`g6e.8xlarge`) | 10915.0 s | Graviton4 (`c8g.8xlarge`) | 32184.0 s | **2.95x** | $14.57 vs $12.18 | **-20%** |
| paimon | pk-compaction-50000000x4 | A10G (`g5.2xlarge`) | 8.103 s | Xeon 6 (`m8id.8xlarge`) | 7.298 s | **0.9x** | 0.27 ¢ vs 0.45 ¢ | **39%** |
| paimon | pk-compaction-50000000x4 | A10G (`g5.4xlarge`) | 6.986 s | Xeon 6 (`m8id.8xlarge`) | 7.298 s | **1.04x** | 0.33 ¢ vs 0.45 ¢ | **26%** |
| paimon | pk-compaction-50000000x4 | L4 (`g6.2xlarge`) | 7.045 s | Xeon 6 (`m8id.8xlarge`) | 7.298 s | **1.04x** | 0.19 ¢ vs 0.45 ¢ | **57%** |
| paimon | pk-compaction-50000000x4 | L40S (`g6e.2xlarge`) | 6.39 s | Xeon 6 (`m8id.8xlarge`) | 7.298 s | **1.14x** | 0.40 ¢ vs 0.45 ¢ | **11%** |
| spark | movielens-25m-9998000pairs | A10G (`g5.2xlarge`) | 52.195 s | Xeon 6 (`m8id.8xlarge`) | 129.135 s | **2.47x** | 1.76 ¢ vs 7.96 ¢ | **78%** |
| spark | movielens-25m-9998000pairs | A10G (`g5.4xlarge`) | 52.373 s | Xeon 6 (`m8id.8xlarge`) | 129.135 s | **2.47x** | 2.50 ¢ vs 7.96 ¢ | **69%** |
| spark | movielens-25m-9998000pairs | L4 (`g6.2xlarge`) | 43.122 s | Xeon 6 (`m8id.8xlarge`) | 129.135 s | **2.99x** | 1.17 ¢ vs 7.96 ¢ | **85%** |
| spark | movielens-25m-9998000pairs | L40S (`g6e.2xlarge`) | 40.651 s | Xeon 6 (`m8id.8xlarge`) | 129.135 s | **3.18x** | 2.53 ¢ vs 7.96 ¢ | **68%** |
| trino | tpch-sf10-q1 | A10G (`g5.2xlarge`) | 0.108 s | Xeon 6 (`m8id.8xlarge`) | 0.407 s | **3.77x** | 0.00 ¢ vs 0.03 ¢ | **85%** |
| trino | tpch-sf10-q1 | A10G (`g5.4xlarge`) | 0.109 s | Xeon 6 (`m8id.8xlarge`) | 0.407 s | **3.73x** | 0.01 ¢ vs 0.03 ¢ | **79%** |
| trino | tpch-sf10-q1 | L4 (`g6.2xlarge`) | 0.108 s | Xeon 6 (`m8id.8xlarge`) | 0.407 s | **3.77x** | 0.00 ¢ vs 0.03 ¢ | **88%** |
| trino | tpch-sf10-q1 | L40S (`g6e.2xlarge`) | 0.093 s | Xeon 6 (`m8id.8xlarge`) | 0.407 s | **4.38x** | 0.01 ¢ vs 0.03 ¢ | **77%** |
| trino | tpch-sf10-q12 | A10G (`g5.2xlarge`) | 0.145 s | Xeon 6 (`m8id.8xlarge`) | 0.451 s | **3.11x** | 0.01 ¢ vs 0.03 ¢ | **82%** |
| trino | tpch-sf10-q12 | A10G (`g5.4xlarge`) | 0.135 s | Xeon 6 (`m8id.8xlarge`) | 0.451 s | **3.34x** | 0.01 ¢ vs 0.03 ¢ | **77%** |
| trino | tpch-sf10-q12 | L4 (`g6.2xlarge`) | 0.112 s | Xeon 6 (`m8id.8xlarge`) | 0.451 s | **4.03x** | 0.00 ¢ vs 0.03 ¢ | **89%** |
| trino | tpch-sf10-q12 | L40S (`g6e.2xlarge`) | 0.111 s | Xeon 6 (`m8id.8xlarge`) | 0.451 s | **4.06x** | 0.01 ¢ vs 0.03 ¢ | **75%** |
| trino | tpch-sf10-q14 | A10G (`g5.2xlarge`) | 0.085 s | Xeon 6 (`m8id.8xlarge`) | 0.504 s | **5.93x** | 0.00 ¢ vs 0.03 ¢ | **91%** |
| trino | tpch-sf10-q14 | A10G (`g5.4xlarge`) | 0.084 s | Xeon 6 (`m8id.8xlarge`) | 0.504 s | **6.0x** | 0.00 ¢ vs 0.03 ¢ | **87%** |
| trino | tpch-sf10-q14 | L4 (`g6.2xlarge`) | 0.076 s | Xeon 6 (`m8id.8xlarge`) | 0.504 s | **6.63x** | 0.00 ¢ vs 0.03 ¢ | **93%** |
| trino | tpch-sf10-q14 | L40S (`g6e.2xlarge`) | 0.065 s | Xeon 6 (`m8id.8xlarge`) | 0.504 s | **7.75x** | 0.00 ¢ vs 0.03 ¢ | **87%** |
| trino | tpch-sf10-q3 | A10G (`g5.2xlarge`) | 0.209 s | Xeon 6 (`m8id.8xlarge`) | 0.756 s | **3.62x** | 0.01 ¢ vs 0.05 ¢ | **85%** |
| trino | tpch-sf10-q3 | A10G (`g5.4xlarge`) | 0.174 s | Xeon 6 (`m8id.8xlarge`) | 0.756 s | **4.34x** | 0.01 ¢ vs 0.05 ¢ | **82%** |
| trino | tpch-sf10-q3 | L4 (`g6.2xlarge`) | 0.17 s | Xeon 6 (`m8id.8xlarge`) | 0.756 s | **4.45x** | 0.01 ¢ vs 0.05 ¢ | **90%** |
| trino | tpch-sf10-q3 | L40S (`g6e.2xlarge`) | 0.145 s | Xeon 6 (`m8id.8xlarge`) | 0.756 s | **5.21x** | 0.01 ¢ vs 0.05 ¢ | **81%** |
| trino | tpch-sf10-q6 | A10G (`g5.2xlarge`) | 0.058 s | Xeon 6 (`m8id.8xlarge`) | 0.213 s | **3.67x** | 0.00 ¢ vs 0.01 ¢ | **85%** |
| trino | tpch-sf10-q6 | A10G (`g5.4xlarge`) | 0.055 s | Xeon 6 (`m8id.8xlarge`) | 0.213 s | **3.87x** | 0.00 ¢ vs 0.01 ¢ | **80%** |
| trino | tpch-sf10-q6 | L4 (`g6.2xlarge`) | 0.052 s | Xeon 6 (`m8id.8xlarge`) | 0.213 s | **4.1x** | 0.00 ¢ vs 0.01 ¢ | **89%** |
| trino | tpch-sf10-q6 | L40S (`g6e.2xlarge`) | 0.041 s | Xeon 6 (`m8id.8xlarge`) | 0.213 s | **5.2x** | 0.00 ¢ vs 0.01 ¢ | **81%** |
| trino | tpch-sf30-q1 | A10G (`g5.4xlarge`) | 0.138 s | Xeon 6 (`m8id.8xlarge`) | 0.721 s | **5.22x** | 0.01 ¢ vs 0.04 ¢ | **85%** |
| trino | tpch-sf30-q1 | L40S (`g6e.2xlarge`) | 0.114 s | Xeon 6 (`m8id.8xlarge`) | 0.721 s | **6.32x** | 0.01 ¢ vs 0.04 ¢ | **84%** |
| trino | tpch-sf30-q12 | A10G (`g5.4xlarge`) | 2.136 s | Xeon 6 (`m8id.8xlarge`) | 0.63 s | **0.29x** | 0.10 ¢ vs 0.04 ¢ | **-163%** |
| trino | tpch-sf30-q12 | L40S (`g6e.2xlarge`) | 0.178 s | Xeon 6 (`m8id.8xlarge`) | 0.63 s | **3.54x** | 0.01 ¢ vs 0.04 ¢ | **71%** |
| trino | tpch-sf30-q14 | A10G (`g5.4xlarge`) | 0.117 s | Xeon 6 (`m8id.8xlarge`) | 0.845 s | **7.22x** | 0.01 ¢ vs 0.05 ¢ | **89%** |
| trino | tpch-sf30-q14 | L40S (`g6e.2xlarge`) | 0.102 s | Xeon 6 (`m8id.8xlarge`) | 0.845 s | **8.28x** | 0.01 ¢ vs 0.05 ¢ | **88%** |
| trino | tpch-sf30-q3 | A10G (`g5.4xlarge`) | 2.98 s | Xeon 6 (`m8id.8xlarge`) | 1.165 s | **0.39x** | 0.14 ¢ vs 0.07 ¢ | **-99%** |
| trino | tpch-sf30-q3 | L40S (`g6e.2xlarge`) | 3.861 s | Xeon 6 (`m8id.8xlarge`) | 1.165 s | **0.3x** | 0.24 ¢ vs 0.07 ¢ | **-235%** |
| trino | tpch-sf30-q6 | A10G (`g5.4xlarge`) | 0.077 s | Xeon 6 (`m8id.8xlarge`) | 0.274 s | **3.56x** | 0.00 ¢ vs 0.02 ¢ | **78%** |
| trino | tpch-sf30-q6 | L40S (`g6e.2xlarge`) | 0.058 s | Xeon 6 (`m8id.8xlarge`) | 0.274 s | **4.72x** | 0.00 ¢ vs 0.02 ¢ | **79%** |

Cost per run = on-demand price x time. A negative cost reduction means the GPU instance cost more for that run. All answers equal to the engine's own.
