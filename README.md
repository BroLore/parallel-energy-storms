# Energy Storms: MPI+OpenMP and CUDA

This project was developed for the **Multi-core Programming** course (B.Sc. in Computer Science, Sapienza University of Rome). Starting from the sequential C code of the EduHPC'18 *Energy Storms* assignment, we built two parallel implementations, a hybrid **MPI+OpenMP** version for a multi-node CPU cluster and a **CUDA** version for GPU.

> [!WARNING]
> **Start with the report: [Read the full report (PDF)](report/report.pdf)**
>
> This README is only a quick summary and doesn't come close to covering the actual work. If you want to understand the algorithm, profiling results, design choices, and scaling analysis, read the report.

## Highlights

| Version | Hardware | Workload | Time | Speedup |
| --- | --- | --- | ---: | ---: |
| **MPI + OpenMP** | 4 nodes × 2 AMD EPYC 7301 (128 cores) | Test 7 (`L = 1M, P = 45k`) | **69.8 ms** | **103.9×** (81.2% eff. vs. 1-core optimized) |
| **CUDA** | NVIDIA RTX 6000 | Test 7 (`L = 1M, P = 45k`) | **70.4 ms** | **1581×** over original sequential (up to **~2000×** on larger custom tests) |

| MPI+OpenMP Strong Scaling (1 → 128 cores) | CUDA Scaling Sweep (100 custom tests) |
| :---: | :---: |
| <img src="report/images/mpi-omp/01_strong_scaling_speedup.png" alt="MPI+OpenMP Strong Scaling Speedup" width="430" /> | <img src="report/images/cuda/cuda_scaling_heatmap.png" alt="CUDA Execution Time Scaling Heatmap" width="360" /> |

*Full strong/weak scaling plots, efficiency heatmaps, and raw profiler outputs are in **[report/report.pdf](report/report.pdf)**.*

## Approach

#### Profiling & Single-Core Optimization

- **Measurements first:** Used `perf` (L1, L2, L3, and RAM) and `Callgrind` on the sequential code, `MPI_Wtime` per-phase timers on the cluster, and CUDA events on the GPU to find bottlenecks and verify each change. Without Nsight on the cluster, we confirmed the GPU kernel was compute-bound through a controlled math-vs-memory experiment.
- **Single-core (~3.4× speedup):** Before parallelizing, we removed redundant operations from the main loop and replaced repeated expensive math calls with a precomputed lookup table, verifying with `perf` that the speedup held from L1 cache up to main memory.

#### Hybrid MPI + OpenMP

- **Distributed memory:** Distributed data across MPI ranks with non-blocking boundary exchanges (`MPI_Isend`/`MPI_Irecv`) and a single `MPI_MAXLOC` collective reduction.
- **NUMA-aware OpenMP:** Matched the cluster's NUMA topology (1 MPI rank × 4 OpenMP threads per 4-core NUMA domain, bound to physical cores to stay local to each 16 MB L3 slice), used manual thread partitioning to avoid barrier overhead and false sharing, and wrote a custom `#pragma omp declare reduction`.
- **SIMD vectorization:** Unlocked `#pragma omp simd` vectorization with 64-byte aligned memory (`posix_memalign`) and branch elimination (including proving one guard branch was mathematically dead code).

#### CUDA

- **Kernels & memory:** Wrote dedicated kernels for each simulation phase and tuned the block size, using shared-memory tiling with cooperative loading, register-level accumulation to cut global memory traffic, and eliminating a device-to-device `cudaMemcpy`.
- **Warp & block primitives:** Used warp shuffle primitives (`__shfl_up_sync`/`__shfl_down_sync`) for register-to-register neighbor reads in the stencil kernel, and implemented a two-stage shared-memory binary-tree reduction.
- **Precision trade-off:** Tried `rsqrtf()` (~3× faster), but skipped it since the precision loss broke the exact output check.

#### Custom Scaling Suite

- Alongside the standard benchmarks, we generated a 10×10 grid of 100 custom inputs by doubling both problem dimensions from 2,048 up to 1,048,576 ($2^{11}$ to $2^{20}$), with automated Slurm runs and plots to study strong and weak scaling across NUMA, socket, and node boundaries.

## Repository Structure

Our main contributions are the two parallel cores, the benchmarking/plotting suite, and the report:

- [`energy_storms_mpi_omp_core.c`](energy_storms_mpi_omp_core.c): hybrid MPI+OpenMP implementation
- [`energy_storms_cuda_core.cu`](energy_storms_cuda_core.cu): CUDA implementation
- [`report/report.pdf`](report/report.pdf): full performance analysis (Typst source in [`report/`](report/))
- [`testing/`](testing/): custom test generators, Slurm benchmark scripts, and plotting scripts

## Building & Running

The sequential reference builds and runs on any machine with `gcc`:

```sh
make energy_storms_seq
./energy_storms_seq 20000 testing/test_files/test_02_a30k_p20k_w{1,2,3,4,5,6}
```

The MPI+OpenMP (`student.mk`), CUDA, and Slurm benchmarking targets are configured for the Sapienza cluster. To list all test, benchmark, and plot targets:

```sh
make -C testing help
```

## Credits & License

Based on the EduHPC 2018 Peachy Assignment by Arturo Gonzalez-Escribano and Eduardo Rodriguez-Gutiez (Grupo Trasgo, Universidad de Valladolid, Spain). Licensed under [CC BY-SA 4.0](LICENSE).
