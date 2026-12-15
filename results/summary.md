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
| paimon | tpch-sf10-lineitem-rf4-compaction | L4 (`g6.2xlarge`) | 9.902 s | Xeon 6 (`m8id.8xlarge`) | 10.492 s | **1.06x** | 0.27 ¢ vs 0.65 ¢ | **58%** |
| paimon | tpch-sf10-lineitem-rf4-compaction | L40S (`g6e.2xlarge`) | 9.74 s | Xeon 6 (`m8id.8xlarge`) | 10.492 s | **1.08x** | 0.61 ¢ vs 0.65 ¢ | **6%** |
| spark | movielens-25m-9998000pairs | A10G (`g5.2xlarge`) | 52.195 s | Xeon 6 (`m8id.8xlarge`) | 129.135 s | **2.47x** | 1.76 ¢ vs 7.96 ¢ | **78%** |
| spark | movielens-25m-9998000pairs | A10G (`g5.4xlarge`) | 52.373 s | Xeon 6 (`m8id.8xlarge`) | 129.135 s | **2.47x** | 2.50 ¢ vs 7.96 ¢ | **69%** |
| spark | movielens-25m-9998000pairs | L4 (`g6.2xlarge`) | 43.122 s | Xeon 6 (`m8id.8xlarge`) | 129.135 s | **2.99x** | 1.17 ¢ vs 7.96 ¢ | **85%** |
| spark | movielens-25m-9998000pairs | L40S (`g6e.2xlarge`) | 40.651 s | Xeon 6 (`m8id.8xlarge`) | 129.135 s | **3.18x** | 2.53 ¢ vs 7.96 ¢ | **68%** |
| trino | tpch-sf10-all22 | L4 (`g6.2xlarge`) | 32.125 s | Xeon 6 (`m8id.8xlarge`) | 14.98 s | **0.47x** | 0.87 ¢ vs 0.92 ¢ | **5%** |
| trino | tpch-sf10-all22 | L40S (`g6e.2xlarge`) | 27.153 s | Xeon 6 (`m8id.8xlarge`) | 14.98 s | **0.55x** | 1.69 ¢ vs 0.92 ¢ | **-83%** |
| trino | tpch-sf10-q01 | L4 (`g6.2xlarge`) | 0.104 s | Xeon 6 (`m8id.8xlarge`) | 0.455 s | **4.38x** | 0.00 ¢ vs 0.03 ¢ | **90%** |
| trino | tpch-sf10-q01 | L40S (`g6e.2xlarge`) | 0.085 s | Xeon 6 (`m8id.8xlarge`) | 0.455 s | **5.35x** | 0.01 ¢ vs 0.03 ¢ | **81%** |
| trino | tpch-sf10-q02 | L4 (`g6.2xlarge`) | 0.502 s | Xeon 6 (`m8id.8xlarge`) | 0.374 s | **0.75x** | 0.01 ¢ vs 0.02 ¢ | **41%** |
| trino | tpch-sf10-q02 | L40S (`g6e.2xlarge`) | 0.488 s | Xeon 6 (`m8id.8xlarge`) | 0.374 s | **0.77x** | 0.03 ¢ vs 0.02 ¢ | **-32%** |
| trino | tpch-sf10-q03 | L4 (`g6.2xlarge`) | 4.425 s | Xeon 6 (`m8id.8xlarge`) | 0.727 s | **0.16x** | 0.12 ¢ vs 0.04 ¢ | **-168%** |
| trino | tpch-sf10-q03 | L40S (`g6e.2xlarge`) | 0.171 s | Xeon 6 (`m8id.8xlarge`) | 0.727 s | **4.25x** | 0.01 ¢ vs 0.04 ¢ | **76%** |
| trino | tpch-sf10-q04 | L4 (`g6.2xlarge`) | 1.534 s | Xeon 6 (`m8id.8xlarge`) | 0.5 s | **0.33x** | 0.04 ¢ vs 0.03 ¢ | **-35%** |
| trino | tpch-sf10-q04 | L40S (`g6e.2xlarge`) | 1.565 s | Xeon 6 (`m8id.8xlarge`) | 0.5 s | **0.32x** | 0.10 ¢ vs 0.03 ¢ | **-216%** |
| trino | tpch-sf10-q05 | L4 (`g6.2xlarge`) | 0.625 s | Xeon 6 (`m8id.8xlarge`) | 0.934 s | **1.49x** | 0.02 ¢ vs 0.06 ¢ | **70%** |
| trino | tpch-sf10-q05 | L40S (`g6e.2xlarge`) | 0.59 s | Xeon 6 (`m8id.8xlarge`) | 0.934 s | **1.58x** | 0.04 ¢ vs 0.06 ¢ | **36%** |
| trino | tpch-sf10-q06 | L4 (`g6.2xlarge`) | 0.047 s | Xeon 6 (`m8id.8xlarge`) | 0.183 s | **3.89x** | 0.00 ¢ vs 0.01 ¢ | **89%** |
| trino | tpch-sf10-q06 | L40S (`g6e.2xlarge`) | 0.035 s | Xeon 6 (`m8id.8xlarge`) | 0.183 s | **5.23x** | 0.00 ¢ vs 0.01 ¢ | **81%** |
| trino | tpch-sf10-q07 | L4 (`g6.2xlarge`) | 1.253 s | Xeon 6 (`m8id.8xlarge`) | 0.634 s | **0.51x** | 0.03 ¢ vs 0.04 ¢ | **13%** |
| trino | tpch-sf10-q07 | L40S (`g6e.2xlarge`) | 1.324 s | Xeon 6 (`m8id.8xlarge`) | 0.634 s | **0.48x** | 0.08 ¢ vs 0.04 ¢ | **-111%** |
| trino | tpch-sf10-q08 | L4 (`g6.2xlarge`) | 1.309 s | Xeon 6 (`m8id.8xlarge`) | 0.756 s | **0.58x** | 0.04 ¢ vs 0.05 ¢ | **24%** |
| trino | tpch-sf10-q08 | L40S (`g6e.2xlarge`) | 1.229 s | Xeon 6 (`m8id.8xlarge`) | 0.756 s | **0.62x** | 0.08 ¢ vs 0.05 ¢ | **-64%** |
| trino | tpch-sf10-q09 | L4 (`g6.2xlarge`) | 2.822 s | Xeon 6 (`m8id.8xlarge`) | 1.072 s | **0.38x** | 0.08 ¢ vs 0.07 ¢ | **-16%** |
| trino | tpch-sf10-q09 | L40S (`g6e.2xlarge`) | 2.745 s | Xeon 6 (`m8id.8xlarge`) | 1.072 s | **0.39x** | 0.17 ¢ vs 0.07 ¢ | **-159%** |
| trino | tpch-sf10-q10 | L4 (`g6.2xlarge`) | 0.966 s | Xeon 6 (`m8id.8xlarge`) | 1.2 s | **1.24x** | 0.03 ¢ vs 0.07 ¢ | **65%** |
| trino | tpch-sf10-q10 | L40S (`g6e.2xlarge`) | 0.97 s | Xeon 6 (`m8id.8xlarge`) | 1.2 s | **1.24x** | 0.06 ¢ vs 0.07 ¢ | **18%** |
| trino | tpch-sf10-q11 | L4 (`g6.2xlarge`) | 0.108 s | Xeon 6 (`m8id.8xlarge`) | 0.185 s | **1.71x** | 0.00 ¢ vs 0.01 ¢ | **74%** |
| trino | tpch-sf10-q11 | L40S (`g6e.2xlarge`) | 0.119 s | Xeon 6 (`m8id.8xlarge`) | 0.185 s | **1.55x** | 0.01 ¢ vs 0.01 ¢ | **35%** |
| trino | tpch-sf10-q12 | L4 (`g6.2xlarge`) | 0.093 s | Xeon 6 (`m8id.8xlarge`) | 0.425 s | **4.57x** | 0.00 ¢ vs 0.03 ¢ | **90%** |
| trino | tpch-sf10-q12 | L40S (`g6e.2xlarge`) | 0.081 s | Xeon 6 (`m8id.8xlarge`) | 0.425 s | **5.25x** | 0.01 ¢ vs 0.03 ¢ | **81%** |
| trino | tpch-sf10-q13 | L4 (`g6.2xlarge`) | 2.318 s | Xeon 6 (`m8id.8xlarge`) | 0.699 s | **0.3x** | 0.06 ¢ vs 0.04 ¢ | **-46%** |
| trino | tpch-sf10-q13 | L40S (`g6e.2xlarge`) | 2.349 s | Xeon 6 (`m8id.8xlarge`) | 0.699 s | **0.3x** | 0.15 ¢ vs 0.04 ¢ | **-240%** |
| trino | tpch-sf10-q14 | L4 (`g6.2xlarge`) | 0.061 s | Xeon 6 (`m8id.8xlarge`) | 0.46 s | **7.54x** | 0.00 ¢ vs 0.03 ¢ | **94%** |
| trino | tpch-sf10-q14 | L40S (`g6e.2xlarge`) | 0.058 s | Xeon 6 (`m8id.8xlarge`) | 0.46 s | **7.93x** | 0.00 ¢ vs 0.03 ¢ | **87%** |
| trino | tpch-sf10-q15 | L4 (`g6.2xlarge`) | 1.144 s | Xeon 6 (`m8id.8xlarge`) | 0.431 s | **0.38x** | 0.03 ¢ vs 0.03 ¢ | **-17%** |
| trino | tpch-sf10-q15 | L40S (`g6e.2xlarge`) | 1.257 s | Xeon 6 (`m8id.8xlarge`) | 0.431 s | **0.34x** | 0.08 ¢ vs 0.03 ¢ | **-195%** |
| trino | tpch-sf10-q16 | L4 (`g6.2xlarge`) | 0.589 s | Xeon 6 (`m8id.8xlarge`) | 0.447 s | **0.76x** | 0.02 ¢ vs 0.03 ¢ | **42%** |
| trino | tpch-sf10-q16 | L40S (`g6e.2xlarge`) | 0.594 s | Xeon 6 (`m8id.8xlarge`) | 0.447 s | **0.75x** | 0.04 ¢ vs 0.03 ¢ | **-34%** |
| trino | tpch-sf10-q17 | L4 (`g6.2xlarge`) | 4.271 s | Xeon 6 (`m8id.8xlarge`) | 2.054 s | **0.48x** | 0.12 ¢ vs 0.13 ¢ | **8%** |
| trino | tpch-sf10-q17 | L40S (`g6e.2xlarge`) | 4.08 s | Xeon 6 (`m8id.8xlarge`) | 2.054 s | **0.5x** | 0.25 ¢ vs 0.13 ¢ | **-101%** |
| trino | tpch-sf10-q18 | L4 (`g6.2xlarge`) | 2.991 s | Xeon 6 (`m8id.8xlarge`) | 0.705 s | **0.24x** | 0.08 ¢ vs 0.04 ¢ | **-87%** |
| trino | tpch-sf10-q18 | L40S (`g6e.2xlarge`) | 2.849 s | Xeon 6 (`m8id.8xlarge`) | 0.705 s | **0.25x** | 0.18 ¢ vs 0.04 ¢ | **-308%** |
| trino | tpch-sf10-q19 | L4 (`g6.2xlarge`) | 1.011 s | Xeon 6 (`m8id.8xlarge`) | 0.403 s | **0.4x** | 0.03 ¢ vs 0.03 ¢ | **-11%** |
| trino | tpch-sf10-q19 | L40S (`g6e.2xlarge`) | 0.931 s | Xeon 6 (`m8id.8xlarge`) | 0.403 s | **0.43x** | 0.06 ¢ vs 0.03 ¢ | **-134%** |
| trino | tpch-sf10-q20 | L4 (`g6.2xlarge`) | 0.833 s | Xeon 6 (`m8id.8xlarge`) | 0.406 s | **0.49x** | 0.02 ¢ vs 0.03 ¢ | **10%** |
| trino | tpch-sf10-q20 | L40S (`g6e.2xlarge`) | 0.882 s | Xeon 6 (`m8id.8xlarge`) | 0.406 s | **0.46x** | 0.06 ¢ vs 0.03 ¢ | **-120%** |
| trino | tpch-sf10-q21 | L4 (`g6.2xlarge`) | 4.505 s | Xeon 6 (`m8id.8xlarge`) | 1.691 s | **0.38x** | 0.12 ¢ vs 0.10 ¢ | **-17%** |
| trino | tpch-sf10-q21 | L40S (`g6e.2xlarge`) | 4.189 s | Xeon 6 (`m8id.8xlarge`) | 1.691 s | **0.4x** | 0.26 ¢ vs 0.10 ¢ | **-150%** |
| trino | tpch-sf10-q22 | L4 (`g6.2xlarge`) | 0.614 s | Xeon 6 (`m8id.8xlarge`) | 0.239 s | **0.39x** | 0.02 ¢ vs 0.01 ¢ | **-13%** |
| trino | tpch-sf10-q22 | L40S (`g6e.2xlarge`) | 0.562 s | Xeon 6 (`m8id.8xlarge`) | 0.239 s | **0.43x** | 0.03 ¢ vs 0.01 ¢ | **-138%** |
| trino | tpch-sf30-all22 | L40S (`g6e.2xlarge`) | 89.804 s | Xeon 6 (`m8id.8xlarge`) | 38.989 s | **0.43x** | 5.59 ¢ vs 2.40 ¢ | **-133%** |
| trino | tpch-sf30-q01 | L40S (`g6e.2xlarge`) | 0.078 s | Xeon 6 (`m8id.8xlarge`) | 0.743 s | **9.53x** | 0.01 ¢ vs 0.05 ¢ | **89%** |
| trino | tpch-sf30-q02 | L40S (`g6e.2xlarge`) | 0.71 s | Xeon 6 (`m8id.8xlarge`) | 0.47 s | **0.66x** | 0.04 ¢ vs 0.03 ¢ | **-53%** |
| trino | tpch-sf30-q03 | L40S (`g6e.2xlarge`) | 3.814 s | Xeon 6 (`m8id.8xlarge`) | 1.142 s | **0.3x** | 0.24 ¢ vs 0.07 ¢ | **-238%** |
| trino | tpch-sf30-q04 | L40S (`g6e.2xlarge`) | 4.692 s | Xeon 6 (`m8id.8xlarge`) | 1.184 s | **0.25x** | 0.29 ¢ vs 0.07 ¢ | **-301%** |
| trino | tpch-sf30-q05 | L40S (`g6e.2xlarge`) | 3.537 s | Xeon 6 (`m8id.8xlarge`) | 1.368 s | **0.39x** | 0.22 ¢ vs 0.08 ¢ | **-161%** |
| trino | tpch-sf30-q06 | L40S (`g6e.2xlarge`) | 0.044 s | Xeon 6 (`m8id.8xlarge`) | 0.269 s | **6.11x** | 0.00 ¢ vs 0.02 ¢ | **83%** |
| trino | tpch-sf30-q07 | L40S (`g6e.2xlarge`) | 3.103 s | Xeon 6 (`m8id.8xlarge`) | 1.079 s | **0.35x** | 0.19 ¢ vs 0.07 ¢ | **-191%** |
| trino | tpch-sf30-q08 | L40S (`g6e.2xlarge`) | 2.717 s | Xeon 6 (`m8id.8xlarge`) | 1.074 s | **0.4x** | 0.17 ¢ vs 0.07 ¢ | **-156%** |
| trino | tpch-sf30-q09 | L40S (`g6e.2xlarge`) | 18.129 s | Xeon 6 (`m8id.8xlarge`) | 12.757 s | **0.7x** | 1.13 ¢ vs 0.79 ¢ | **-44%** |
| trino | tpch-sf30-q10 | L40S (`g6e.2xlarge`) | 1.808 s | Xeon 6 (`m8id.8xlarge`) | 1.915 s | **1.06x** | 0.11 ¢ vs 0.12 ¢ | **5%** |
| trino | tpch-sf30-q11 | L40S (`g6e.2xlarge`) | 0.179 s | Xeon 6 (`m8id.8xlarge`) | 0.272 s | **1.52x** | 0.01 ¢ vs 0.02 ¢ | **33%** |
| trino | tpch-sf30-q12 | L40S (`g6e.2xlarge`) | 0.14 s | Xeon 6 (`m8id.8xlarge`) | 0.504 s | **3.6x** | 0.01 ¢ vs 0.03 ¢ | **72%** |
| trino | tpch-sf30-q13 | L40S (`g6e.2xlarge`) | 7.85 s | Xeon 6 (`m8id.8xlarge`) | 1.817 s | **0.23x** | 0.49 ¢ vs 0.11 ¢ | **-337%** |
| trino | tpch-sf30-q14 | L40S (`g6e.2xlarge`) | 0.102 s | Xeon 6 (`m8id.8xlarge`) | 0.768 s | **7.53x** | 0.01 ¢ vs 0.05 ¢ | **87%** |
| trino | tpch-sf30-q15 | L40S (`g6e.2xlarge`) | 3.763 s | Xeon 6 (`m8id.8xlarge`) | 0.974 s | **0.26x** | 0.23 ¢ vs 0.06 ¢ | **-291%** |
| trino | tpch-sf30-q16 | L40S (`g6e.2xlarge`) | 1.199 s | Xeon 6 (`m8id.8xlarge`) | 0.625 s | **0.52x** | 0.07 ¢ vs 0.04 ¢ | **-94%** |
| trino | tpch-sf30-q17 | L40S (`g6e.2xlarge`) | 11.94 s | Xeon 6 (`m8id.8xlarge`) | 0.674 s | **0.06x** | 0.74 ¢ vs 0.04 ¢ | **-1691%** |
| trino | tpch-sf30-q18 | L40S (`g6e.2xlarge`) | 5.836 s | Xeon 6 (`m8id.8xlarge`) | 4.312 s | **0.74x** | 0.36 ¢ vs 0.27 ¢ | **-37%** |
| trino | tpch-sf30-q19 | L40S (`g6e.2xlarge`) | 3.114 s | Xeon 6 (`m8id.8xlarge`) | 0.834 s | **0.27x** | 0.19 ¢ vs 0.05 ¢ | **-277%** |
| trino | tpch-sf30-q20 | L40S (`g6e.2xlarge`) | 2.224 s | Xeon 6 (`m8id.8xlarge`) | 0.793 s | **0.36x** | 0.14 ¢ vs 0.05 ¢ | **-183%** |
| trino | tpch-sf30-q21 | L40S (`g6e.2xlarge`) | 13.545 s | Xeon 6 (`m8id.8xlarge`) | 4.804 s | **0.35x** | 0.84 ¢ vs 0.30 ¢ | **-185%** |
| trino | tpch-sf30-q22 | L40S (`g6e.2xlarge`) | 1.28 s | Xeon 6 (`m8id.8xlarge`) | 0.611 s | **0.48x** | 0.08 ¢ vs 0.04 ¢ | **-112%** |

Cost per run = on-demand price x time. A negative cost reduction means the GPU instance cost more for that run. All answers equal to the engine's own.
