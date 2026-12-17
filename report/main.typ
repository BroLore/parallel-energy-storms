#import "style.typ": *
#import "@preview/algorithmic:1.0.7": *

#show: Template.with(
  title: [Energy Storms MPI-OMP/CUDA Parallelization Report],
  authors: (
    (name: "Lorenzo Rufo"),
    (name: "Matteo Rima")
  ),
  lang: "en"
)

#columns(2)[
= Introduction
This report details the parallelization of the "Storms of high-energy particles" simulator, an exercise based on an EduHPC'18 Peachy Assignment @handout. This project was developed as part of the Multi-core Programming course for the Bachelor's Degree in Computer Science at Sapienza University of Rome.
For this assignment, we were provided with a sequential code @seq-core that simulates the effects of high-energy particle bombardment on a surface. The objective is to parallelize the given algorithm without altering its results.

For more details on the assignment's objectives and the program's functionality, refer to the assignment handout @handout.

== Algorithm Structure

The simulation simplifies the exposed surface into a 1D array (layer) that stores the accumulated energy at each point. The incoming energy particles are grouped into waves, and the core algorithm executes three main phases for each of these waves:
  1. *Bombardment*: Each particle strikes the layer. Particle energy is distributed across the entire layer, attenuating as the distance from the impact point increases.
  2. *Relaxation*: The material reacts by slightly distributing its charge. Each point of the layer is updated by averaging its value with its adjacent points.
  3. *Maximum Search*: The point with the maximum energy is located and its value and position are stored.

*Program Time Complexity:* If we define $W$ as the number of waves, $P$ as the number of particles per wave, and $L$ as the layer size, the time complexity of the core algorithm is

$ cal(O)(W times P times L) $

Breaking this down per wave, the Bombardment phase requires $cal(O)(P times L)$, while the Relaxation and Maximum Search phases each require $cal(O)(L)$.

== Sequential Implementation

The sequential `C` program follows the previously specified algorithm. The complete implementation can be found in the file `energy_storms_core.c` @seq-core.

=== Sequential Profiling <seq-profiling>

To identify bottlenecks and determine where to focus our parallelization efforts, we profiled the sequential code (on the default Test 2 @standard_tests) using Perf @perf-profiler to determine the cache miss percentage, and Callgrind @valgrind-profiler to estimate CPU cycles.

The *Perf profiling results* (full log in Appendix @app-perf-seq) indicate a very low cache-miss rate of *0.62%* (on test 2 @standard_tests).

The *Callgrind profiling results* (full log in Appendix @callgrind-cest) reveal that *97%* of the total execution time (on test 2 @standard_tests) is spent in the bombardment phase, specifically within the `update()` function.
#figure(
  image("images/seq/sequential_treemap.svg"),
  caption: [Callgrind Tree Map of the sequential code]
) <treemap-seq>

#linebreak()
This aligns with the time complexity analysis; however, the high cost also depends on the fact that the `update()` function contains "expensive" operations inside, including absolute value calculations, square roots, floating-point divisions, and conditional branches for threshold checks.

This profiling helped us understand that the program is *compute bound* by the update function and it guided our parallelization strategy: we focused primarily on distributing and optimizing the bombardment phase, while keeping the relaxation and peak detection phases correct.

= MPI-OMP Implementation

This section describes our hybrid parallelization strategy. We first optimized the expensive bombardment phase (@bomb-phase-optimization), then used MPI for inter-node communication (@mpi-parallelization), and finally implemented OpenMP for intra-node work (@omp-parallelization).

As detailed in "Hardware Fine-Tuning" (@hardware-fine-tuning), MPI manages parallelization across both cluster nodes and CPU NUMA nodes, while OpenMP handles the work across the individual cores within each NUMA node.

== Bombardment Phase Optimization <bomb-phase-optimization>

As identified during the sequential profiling, the bombardment phase and specifically the `update()` function are the main computational bottleneck of the program. However, optimizations can be applied to reduce the execution cost.

Before applying any modifications, we established a baseline using the `-O3` compilation flag. Running Test 2 @standard_tests on the cluster returned an average execution time of *13.280s*.

We then implemented the following optimizations.

=== Threshold Pre-computation
In the original code, the threshold condition `THRESHOLD / layer_size` was recalculated for every cell in the layer during the update phase. We moved this constant division out of the loops, precomputing it as a single `threshold` variable.
- *Before:* `energy_k >= THRESHOLD / layer_size`
- *After:* `energy_k >= threshold`

*Result:* The average execution time dropped to *9.925s*, a *25.2%* improvement over the baseline.

=== Energy Attenuation Pre-computation
Similarly, the energy calculation per particle contained a constant division by `layer_size`. By pre-dividing the particle's energy by the layer size in the outer loop, we eliminated a costly floating-point division for every cell in the inner loop.
- *Before:* `energy_k = energy / layer_size / sqrtf(distance);`
- *After:* `energy_k = precomputed_energy / sqrtf(distance);`

*Result:* Evaluated in isolation, this modification reduced the execution time to *10.792s*, an *18.7%* improvement over the baseline.

=== Square Root Lookup Table
The most computationally expensive operation inside the `update()` function was the `sqrtf()` call. Since the maximum possible distance between a particle impact and any cell is strictly bounded by `layer_size`, and the distance is always an integer, we replaced the sqrt calculation with a precomputed lookup table. We allocated an array (`sqrt_table`) and populated it with the necessary square root values before the simulation loops.
- *Before:* `atenuacion = sqrtf((float)distance);`
- *After:* `atenuacion = sqrt_table[distance];`

*Result:* This optimization had the most impact, dropping the execution time to *5.215s*, a *60.7%* improvement over the baseline.

=== Edge Case
It is important to note that the benefit of the square root lookup table diminishes when the number of particles is extremely low compared to a massive layer size, due to the initial overhead of allocating and populating the array. For instance, in Test 8 @standard_tests, the un-optimized version executed in *3.136s*, while the table-optimized version took *3.209s*. This demonstrates that even in a worst-case scenario where the table initialization dominates, the computational costs remain effectively equivalent.

=== Memory Hierarchy & Cache Profiling

To test the impact of our optimizations across the processor's memory hierarchy, we selected layer sizes to target specific cache levels. By calculating the combined memory footprint of the `layer` array and the `sqrtf_table`, we profiled the execution using Perf @perf-profiler across the L1 (96 KB), L2 (512 KB), L3/NUMA node (16 MB), and Main Memory.

#figure(
  table(
    columns: (auto, auto, auto, 1fr),
    align: (left, right, right, right),
    table.header([*Version*], [*Time*], [*Miss %*], [*Refs / Misses*]),

    table.cell(colspan: 4, fill: luma(240))[*L1 Bound* (L=12k, P=180k)],
    [Baseline], [11.82s], [0.31%], [143.4M / 447.3k],
    [Optimized], [*3.46s*], [*0.13%*], [234.0M / 314.4k],

    table.cell(colspan: 4, fill: luma(240))[*L2 Bound* (L=40k, P=120k)],
    [Baseline], [26.24s], [0.36%], [342.3M / 1.2M],
    [Optimized], [*7.71s*], [*0.62%*], [847.3M / 5.2M],

    table.cell(colspan: 4, fill: luma(240))[*L3 Bound* (L=1M, P=15k)],
    [Baseline], [82.10s], [4.06%], [1.97B / 80.1M],
    [Optimized], [*24.19s*], [*1.69%*], [3.80B / 64.3M],

    table.cell(colspan: 4, fill: luma(240))[*RAM Bound* (L=100M, P=1k)],
    [Baseline], [549.329s], [4.12%], [13.4B / 552.5M],
    [Optimized], [*172.36s*], [*1.83%*], [25.8B / 474.2M]
  ),
  caption: [Perf cache analysis and execution time across memory hierarchy]
) <cache-perf-table>

The data demonstrates that introducing the `sqrtf_table` doubles the cache references because mathematical CPU instructions are replaced by memory array lookups.

However, once the dataset size exceeds the L2 cache, the optimized version yields a *lower* cache miss percentage and fewer absolute misses than the baseline. Because the memory accesses to the `sqrtf_table` and the `layer` array are highly predictable and strictly sequential, the hardware can effectively cache them.

=== Final Performance

Regardless of the cache level being utilized, the optimized implementation maintains a consistent execution time *speedup* of approximately *3.4x*.

== MPI Parallelization <mpi-parallelization>

The MPI parallelization strategy was designed to maximize concurrency and minimize collective communication bottlenecks. Our approach is based on three main optimizations:

- *Layer Decomposition*: The global layer is partitioned into smaller chunks distributed among the MPI processes. Each process exclusively computes its local layer chunk. This ensures that the global array is never entirely allocated on a single node, improving memory scalability and locality.

- *Chunk Boundaries Exchange*: To handle the dependencies between chunks during the *relaxation phase*, processes exchange only their boundary elements with neighboring ranks using non-blocking communications (`MPI_Isend` / `MPI_Irecv`) to hide communication latency.

- *MaxLoc Global Reduction*: To find the maximum energy point in the layer after each wave, we execute a single collective reduction using the `MPI_MAXLOC` operation. This strategy finds both the maximum value and its exact position across the distributed layer without requiring multiple operations.

=== Alternative Approaches Considered

Before choosing to use layer decomposition, we considered parallelizing the workload across the outermost simulation loops (storms or particles), but both present fundamental limitations.

*Parallelizing over Storms*:
- This approach limits scalability, as the maximum number of MPI processes cannot exceed the number of storms (which is typically very small).
- It introduces significant load imbalance since some storms may contain more particles than others.
- Merging the results would change the summation order. Due to the non-associativity of floating-point arithmetic, this alters the final results, violating the correctness constraints.

*Parallelizing over Particles*: Processing particles in parallel would change the impact order, and due to the non-associativity of floating-point arithmetic, this results in slightly different values compared to the sequential algorithm, violating the correctness constraints.

=== Replicated sqrt_table Initialization

Unlike the layer, the `sqrt_table` cannot be distributed. Every rank requires the complete table because particle impact can occur anywhere on the global layer, and the distance can span up to the global `layer_size`.

We avoided parallelizing its creation via `MPI_Allgather` because network communication overhead nullifies any compute savings. Instead, since initialization is a $cal(O)(L)$ operation, each rank computes the entire table.

== OpenMP Parallelization <omp-parallelization>

This section shows how we used OpenMP and shared memory to parallelize the `sqrt_table` computation (@sqrt-table-omp), the Bombardment Phase (@bombardment-phase-omp), the Relaxation Phase (@relaxation-phase-omp) and in the end the Maximum Search (@maximum-search-phase-omp).

=== Sqrt Lookup Table Parallelization <sqrt-table-omp>

We utilized a `#pragma omp parallel for schedule(static)` directive over the loop that precomputes the `sqrt_table`. This pragma automatically and evenly distributes the array initialization workload among the available OpenMP threads.

=== Bombardment Phase Parallelization <bombardment-phase-omp>

The specific layer chunk assigned to an MPI process is further logically subdivided among the local OMP threads.

Rather than using a standard `#pragma omp parallel for schedule(static)` construct, we implemented a custom, manual partitioning scheme for the MPI chunk subdivision. This assigns each thread an exclusive, contiguous section of the MPI chunk to update.

To achieve this, we created the `compute_chunk_bounds()` function, which calculates the `sub_global_start` and `sub_global_end` boundary indices for each thread's specific section.

This manual approach was selected because it provides greater flexibility when dealing with nested loops. Specifically, this technique allowed us to parallelize the inner loop that iterates over the layer, while keeping it nested inside the outer loop iterating over the particles.

Furthermore, this implementation eliminates *race conditions* entirely, and any potential *false sharing* is strictly limited to the cache lines at the boundaries of each thread's assigned sub-chunk.

==== Other parallelization strategies

Before settling on our manual partitioning strategy, we evaluated several standard OpenMP approaches, all of which presented significant drawbacks:

- *Parallelizing the Outer Loop (Storms/Particles):* Applying a standard OpenMP `parallel for` to the outer storm or particle loop results in multiple threads attempting to update the same indices of the `layer_chunk` concurrently. This leads to false sharing and data races.

- *Parallelizing the Inner Loop (Layer):* Applying a standard `#pragma omp parallel for` directly to the inner layer loop requires the threads to synchronize at the end of every inner loop. The synchronization overhead introduced completely negates the benefits of parallelization.

- *Inverting the Loop Order:* Swapping the layer loop with the particle loop (iterating over the layer cells in the outer loop, and particles in the inner loop) allows for a standard `#pragma omp parallel for` on the outer layer loop without race conditions. However, this approach destroys the cache locality of the `sqrt_table`, since memory accesses to it are no longer sequential.

=== Relaxation Phase <relaxation-phase-omp>

Since the relaxation phase loop iterations are not interdependent, they can be easily parallelized using a simple `#pragma omp parallel for schedule(static)`.

In this case we used `schedule(static)` since it guarantees an even workload distribution and leverages access locality to the `layer_chunk` and `layer_chunk_copy` to improve memory performance.

=== Maximum Search <maximum-search-phase-omp>

To find the maximum energy value and its position within each MPI process's local chunk, we utilized a custom OpenMP reduction. Since standard OpenMP built-in reductions do not support custom structs, we defined a custom reduction operator @omp-custom-max-reduction-ref to handle our `max_pos` structure:

```
#pragma omp declare reduction(max_pos_red : struct max_pos : omp_out = (omp_in.max > omp_out.max) ? omp_in : omp_out) initializer(omp_priv = {-FLT_MAX, -1})
```

This approach allows us to easily parallelize the search by applying the `#pragma omp parallel for reduction(max_pos_red : local)` directive to the loop. Each thread searches for the maximum value within its section of the MPI layer chunk. The custom reduction automatically merges these local results into a single `max_pos` struct, giving both the maximum accumulated energy (float) and its exact position in the global layer (int).

== Vectorization

To ensure efficient vectorization, we aligned all memory allocations to 64 bytes, which corresponds to the cache line size and to the width of the vector registers. This was achieved using the `posix_memalign` function.

Most of the loops in the code were already highly vectorizable because they contain no branching instructions, have no dependencies between iterations, and perform sequential memory accesses. In these cases we simply added the `simd` clause to our OpenMP directives, to tell the compiler that it is safe to generate SIMD instructions and vectorize the loop.

=== Bombardment Phase Vectorization

Vectorizing the inner loop of the bombardment phase was more difficult. While the loop iterations are completely independent and memory accesses to the layer and `sqrt_table` are sequential, the loop body originally contained 2 `if` statements.

*Eliminating the Absolute Value:* The original implementation used an `if` statement to calculate the absolute value of the distance from the impact point.

To remove this branching, we split the single inner loop into two separate, sequential loops:
1.  A loop from the thread's sub-chunk `start` up to the particle's `impact` point.
2.  A loop from the `impact` point to the thread's sub-chunk `end`.

This completely eliminates the need for absolute value calculations. Also, the distance value becomes perfectly predictable, making the memory accesses to the `sqrt_table` highly vectorizable.

*Eliminating the Threshold Branch:* The second `if` statement inside the inner loop checks if the `attenuated_energy` has fallen below a specific threshold (`THRESHOLD / layer_size`). To eliminate this branch, we mathematically checked whether this condition is ever met in a practical and realistic scenario.

The smallest possible `attenuated_energy` occurs with the minimum initial particle energy ($E_"min" = 1000$) at the maximum possible distance ($d_"max" = "layer_size"$).

Given that `THRESHOLD` is defined as $0.001$, we can set up the following inequality to find when the threshold condition would evaluate to true:

$
"attenuated_energy" &< "THRESHOLD" / "layer_size" \
E_"min" / ("layer_size" dot sqrt(d_"max")) &< 0.001 / "layer_size" \
1000 / ("layer_size" dot sqrt("layer_size")) &< 0.001 / "layer_size"
$

Since $"layer_size" > 0$, we can safely multiply both sides by `layer_size` to simplify the inequality:

$
1000 / sqrt("layer_size") &< 0.001 \
1000 / 0.001 &< sqrt("layer_size") \
10^6 &< sqrt("layer_size") \
"layer_size" &> 10^12
$

This proof demonstrates that the threshold condition will only ever be met if the `layer_size` exceeds $10^12$ (one trillion elements). Since an array this big would require around 4TB of memory, this edge case is not realistic, so we can consider the threshold branch effectively *dead code*.



== Hardware Fine Tuning <hardware-fine-tuning>

Our hardware consists of four cluster nodes, each equipped with two AMD EPYC 7301 processors. Each socket contains 16 physical cores divided into four NUMA nodes (4 cores per NUMA node).

Regarding cache, each core has dedicated L1 (96KB) and L2 (512KB) caches. The L3 cache, which totals 64MB per socket, is partitioned such that each NUMA node has access to a 16MB segment shared among its four local cores.

We mirrored this hardware topology by mapping one MPI process to each NUMA node. Then each process spawns four OpenMP threads, ensuring that every physical core within the NUMA node is occupied by exactly one thread.

This configuration ensures that data remains local within a NUMA node. In fact, since each MPI process is assigned a specific layer "chunk", any two cores accessing the same layer region are guaranteed to reside within the same NUMA node.

The following script translates our hardware mapping strategy into practice:

```
# SLURM Resource Allocation
#SBATCH --nodes=4                                # Cluster Nodes
#SBATCH --ntasks-per-node=8     # MPI Ranks
#SBATCH --cpus-per-task=4           # Cores per Rank

# OpenMP Environment Variables
OMP_TH=${SLURM_CPUS_PER_TASK}
export OMP_PLACES=cores
export OMP_PROC_BIND=close
export OMP_NUM_THREADS=$OMP_TH

# MPI Execution
mpirun -np $MPI_RANKS --map-by ppr:1:numa:pe=${OMP_TH} --bind-to core ./mpi_omp
```

== Profiling

=== Section Profiling

To profile our hybrid MPI-OpenMP implementation, we used `MPI_Wtime()` to measure the execution time of each code section, and selected the result from the core with the maximum execution time.

#figure(
  table(
    columns: (auto, auto, auto, auto),
    align: (left, right, right, right),
    table.header([*Section*], [*Test2*], [*Test7*], [*Test8*]),

    [Total], [33.08ms (100%)], [70.62ms (100%)], [140.42ms (100%)],
    [Initialization], [0.66ms (1.98%)], [1.81ms (2.56%)], [105.08ms (74.83%)],
    [Energy Scaling], [0.31ms (0.92%)], [0.10ms (0.14%)], [0.04ms (0.03%)],
    [Bombardment], [28.24ms (85.36%)], [60.17ms (85.20%)], [5.39ms (3.84%)],
    [Relaxation], [0.06ms (0.18%)], [0.45ms (0.64%)], [14.98ms (10.66%)],
    [Maximum Search], [0.03ms (0.09%)], [0.07ms (0.10%)], [2.88ms (2.05%)],
    [MPI Reduce], [3.80ms (11.47%)], [8.03ms (11.36%)], [12.06ms (8.59%)],
  ),
  caption: [MPI-OpenMP section time measurements for each phase.]
)

These data indicate that the bombardment phase remains by far the most computationally expensive phase of the system in most cases, with the sole exception of Test 8 @standard_tests, which computes only 3 particles.

It is also important to note that the Initialization Phase includes the `sqrt_table` initialization, which is why it is the main bottleneck in the Test 8 profiling.

== Performance Analysis

The program was executed on the University cluster. To test the system alongside the standard benchmarks provided for evaluation, we developed an additional suite of 100 custom tests.

=== Standard Tests

The most relevant standard benchmark tests @standard_tests were executed 20 times each, and the average execution times were recorded.

These benchmarks were run on both the most basic and the most powerful available cluster configurations.

#figure(
  table(
    columns: 5,
    align: (center, left, left, left, left),
    fill: (x, y) => if y == 0 { luma(240) } else { none },

    // Header Row
    [*Test*], [*Avg. Time*], [*Min T.*], [*Max T.*], [*Std Dev*],

    // Data Rows
    [2], [764 ms],  [763 ms],  [767 ms],  [1.2 ms],
    [7], [7254 ms], [7192 ms], [7438 ms], [69.2 ms],
    [8], [2302 ms], [2285 ms], [2311 ms], [7.5 ms],
  ),
  caption: [Default tests Execution Time (MPI-OpenMP) on base configuration (1 Node, 1 Proc, 1 Thread)]
) <mpi-standard-base-table>

#figure(
  table(
    columns: 5,
    align: (center, left, left, left, left),
    fill: (x, y) => if y == 0 { luma(240) } else { none },

    // Header Row
    [*Test*], [*Avg. Time*], [*Min T.*], [*Max T.*], [*Std Dev*],

    // Data Rows
    [2], [33.6 ms],  [31.9 ms],  [35.9 ms],  [1.8 ms],
    [7], [69.8 ms],  [66.5 ms],  [71.4 ms],  [1.4 ms],
    [8], [203.1 ms], [197.8 ms], [209.3 ms], [3.4 ms],
  ),
  caption: [Default tests Execution Time (MPI-OpenMP) on best configuration (4 Nodes, 32 Procs, 128 Threads)]
) <mpi-standard-best-table>

#figure(
  table(
    columns: 4,
    align: (left, center, center, center),
    [*Test*], [*2*], [*7*], [*8*],
    [*Speedup*], [22.7x], [103.9x], [11.3x],
    [*Efficiency*], [17.7%], [81.2%], [8.8%],
  ),
  caption: [Calculated speedup/efficiency between base and best configurations]
) <mpi-standard-speedup-table>

=== Custom Tests

To evaluate the scalability of our hybrid MPI+OpenMP implementation, we generated 100 different test cases, varying in layer size ($L$) and number of particles ($P$).

We targeted the following cluster configurations to see the impact of the hardware architecture on parallel overhead:

- *1 Core*: $1 "Node" times 1 "Proc" times 1 "Thread"$. Absolute baseline for speedup calculations.
- *4 Cores*: $1 "Node" times 1 "Proc" times 4 "Threads"$. Performance within a single NUMA domain.
- *8 Cores*: $1 "Node" times 2 "Procs" times 4 "Threads"$. Measures MPI overhead between two local NUMA nodes.
- *16 Cores*: $1 "Node" times 4 "Procs" times 4 "Threads"$. Fills a single CPU socket (Socket Boundary).
- *32 Cores*: $1 "Node" times 8 "Procs" times 4 "Threads"$. Fills one physical Node, shows inter-socket MPI overhead.
- *64 Cores*: $2 "Nodes" times 8 "Procs" times 4 "Threads"$. Scales to two Nodes; shows inter-node MPI overhead.
- *128 Cores*: $4 "Nodes" times 8 "Procs" times 4 "Threads"$. The maximum available cluster configuration.

#figure(
  image("images/mpi-omp/09_execution_time_heatmap_128_cores.png", width: 100%),
  caption: [MPI-OpenMP 128 Execution Time (logarithmic color scale)],
) <fig-128_ex-time>

==== Strong Scaling

#figure(
  image("images/mpi-omp/01_strong_scaling_speedup.png", width: 100%),
  caption: [MPI-OpenMP Strong Scaling Speedup],
) <fig-strong-speedup>

#figure(
  image("images/mpi-omp/03_strong_scaling_efficiency.png", width: 100%),
  caption: [MPI-OpenMP Strong Scaling Efficiency],
) <fig-strong-efficiency>

As shown in @fig-strong-speedup, in the larger tests the speedup remains almost linear up to 16 cores (the socket boundary). Beyond this point, we observe a slight degradation in efficiency (@fig-strong-efficiency). This is largely attributed to the MPI overhead of communication across different nodes (64/128 cores).

==== Weak Scaling

#figure(
  image("images/mpi-omp/02_weak_scaling_execution_time.png", width: 100%),
  caption: [MPI-OpenMP Weak Scaling Execution Time],
) <fig-weak-time>

#figure(
  image("images/mpi-omp/04_weak_scaling_efficiency.png", width: 100%),
  caption: [MPI-OpenMP Weak Scaling Efficiency],
) <fig-weak-efficiency>

The weak scaling results in @fig-weak-time demonstrate that the implementation handles most workloads effectively. The execution time remains relatively stable, though the impact of network communications becomes visible as we scale from 32 (single node) to 128 cores (four nodes). Regarding efficiency (@fig-weak-efficiency), a larger layer size implies a higher efficiency.

= CUDA Implementation

This section shows how we managed to parallelize the simulator using the CUDA framework.

== Bombardment Phase

As we have seen in the profiling (@seq-profiling), this is the most computationally intensive phase, as the entire layer needs to interact with all the particles in a storm.

To parallelize this we created the `layerUpdateKernel`. It spawns a thread for each layer cell, then each thread computes all the particles, updating its assigned cell.

Because this approach is heavily bound by the global memory accesses to read the particles, we implemented *tiling* on the particles array so that each tile can easily fit in *shared memory*.

- *Cooperative Loading*: The particles of a storm are divided into tiles of `MAX_PARTICLES_PER_TILE`. Threads within a block cooperatively load a tile of particles from the slow global memory into the fast `__shared__` memory.
- *Computation*: Once the tile is loaded each thread independently computes the energy contribution of all particles in the shared memory tile to its assigned `layer` cell. This process is repeated until all tiles of the storm are processed.

=== Computing Optimizations

Profiling the sequential code (@seq-profiling) revealed that division and sqrt operations are one of the primary performance bottlenecks in this phase, so we implemented a few tactics to mitigate this:

- *Threshold Pre-computation*: the threshold has been optimized in the same way as the MPI-OMP implementation by moving the constant division out of the loop.

- *Particles Pre-computation*: We created the `energy_scale_kernel` to pre-compute the operation `energy * 1000.0f / layer_size` on the particles, bringing them to the right scale for the bombardment phase and avoiding repeating this computation for the same particle.

Unlike the MPI-OpenMP version, we chose not to use a precomputed square root lookup table. On a GPU, the latency of reading from the table in global memory is higher than computing `sqrtf()` directly.

=== Memory Optimizations

*Removing Memcpy:* Originally after the bombardment phase a `cudaMemcpyDeviceToDevice` was required to duplicate the updated layer array into `layer_copy`. We eliminated this by modifying the `layerUpdateKernel` to read its initial state from `layer` but write its final accumulated output directly into `layer_copy`.

*Energy Thread Accumulator:* To reduce the number of costly read/write accesses to global memory, each thread utilizes a local register variable (`total_energy_to_add`) as an energy accumulator. Rather than writing to the global layer array after computing each particle, the thread accumulates the energy locally. Then when the particles are all computed the result is moved from the accumulator to the `layer_copy` (global memory).

*Reusable Particle Array:* Because the particles array for each storm is allocated on the host, they must be transferred to the device for the computation. Instead of allocating device memory for all storms at once, we allocate a single device array sized to contain the largest possible storm. In this way we reuse this array, overwriting it via host-to-device transfers as each new wave arrives, drastically reducing memory needed.

== Relaxation Phase

To parallelize the Relaxation Phase in CUDA we designed the `layer_stencil_kernel`, which spawns a thread for each cell of the layer and then computes a 3-point stencil averaging the cells with its two neighbors.

To optimize the memory accesses we utilized the *Warp Shuffle Primitives* @warp-level-primitives-ref (`__shfl_up_sync` and `__shfl_down_sync`) that allow each thread to read its neighbors' values directly from the registers of the other threads in the same warp, drastically reducing the accesses to the global memory.

== Maximum Search Phase

To find the global maximum energy and its corresponding position within the layer, we implemented a Block-Level parallel reduction @cuda-max-reduction-ref that leverages shared memory.

During the program initialization, an array of `max_pos` structures named `d_block_local_max` is allocated on the device. Each structure contains two elements: a float for the energy value and an int for the position. The size of this array matches the initial grid size, allocating exactly one element per block to store its local maximum.

The maximum search is executed in two phases:

*Layer Reduction:* using the `layer_reduction_kernel` we assign each block a section of the layer. The maximum value found by each block is then saved into the `d_block_local_max` array. Since the block size is set to 128 threads, this reduces the data size by a factor of 128.

*Iterative Reduction:* Depending on the size of the initial layer, the resulting `d_block_local_max` array may still contain multiple values. To find the absolute maximum, we apply the `max_reduction_kernel`. Instead of reading from the original layer, this kernel operates directly on the `d_block_local_max` array.

This process is wrapped in a while loop inside the host code. Each iteration reduces the remaining data by another factor equal to the block size (128). The loop continues to launch the reduction kernel, until the data is reduced to a single `max_pos` value.

=== How the Reduction Works

Both kernels use a shared-memory reduction on each block.

*Initialization & Cooperative Loading:* A shared memory array, sized to match the number of threads per block, is created. Each thread loads its respective data (energy and position) into shared memory.

*Binary Tree Reduction:* The threads in each block collectively find the maximum value.

- In the first step, the active thread count is halved. The first half of the threads in the block compare their stored value with the value located at an offset of `block_size/2`. The maximum of these two is saved. This halves the dataset of potential maximums.
- The active thread count is divided by two again (e.g., `block_size/4`), and the remaining active threads compare their values with the new offset.
- *Final Output:* This iterative halving continues until only one active thread per block (Thread 0) remains. Thread 0 now holds the absolute maximum for the entire block and writes this single `max_pos` struct to the output array in global memory.

=== Possible Optimizations

The maximum search phase could potentially be optimized further by implementing warp-level reductions. This technique utilizes warp-level primitives, such as `__shfl_down_sync()`, allowing threads within the same warp to exchange local maximums directly through fast hardware registers. This approach bypasses shared memory access and reduces the number of block-level synchronizations (`__syncthreads()`).

However, guided by our CUDA profiling (@cuda-profiling), we decided that this optimization was not necessary for typical workloads. The reduction phase accounts for a small fraction of the total execution time in standard scenarios:
- Test 2 (Layer: 20k, Particles: 60k): $~0.24%$ of execution time
- Test 7 (Layer: 1M, Particles: 45k): $~0.21%$ of execution time

== Grid Dimensioning and Block Size

- *Block Size:* We selected 128 as the constant `NUM_THREADS_PER_BLOCK`, which on average gives the best results according to our tests.

- *Grid Size:* The grid size is calculated dynamically using: `(layer_size + block_size - 1) / block_size`. This ensures that enough blocks are launched to cover the entire layer size.

#figure(
  image("images/cuda/block_size_plot.pdf", width: 97.50%),
  caption: [Execution time per block size & test type]
)

== Profiling <cuda-profiling>

To profile our CUDA system, we primarily used CUDA events to measure the execution time of each code section. The profiling data is summarized in the following table:

#figure(
  table(
    columns: (auto, auto, auto, auto),
    align: (left, right, right, right),
table.header([*Section*], [*Test2*], [*Test7*], [*Test8*]),

    [Total], [22.596ms (100%)], [70.063ms (100%)], [24.034ms (100%)],
    [Energy Scaling],  [0.241ms (1.07%)], [0.246ms (0.35%)], [0.232ms (0.97%)],
    [Bombardment],  [21.160ms (93.64%)], [68.107ms (97.21%)], [4.898ms (20.38%)],
    [Relaxation],  [0.031ms (0.14%)], [0.092ms (0.13%)], [5.018ms (20.88%)],
    [Maximum Search],  [0.056ms (0.25%)], [0.147ms (0.21%)], [7.490ms (31.16%)],
  ),
  caption: [CUDA Event time measurements for each phase]
)

These data indicate that the bombardment phase remains by far the most computationally expensive phase of the system in most cases, with the sole exception of Test 8 @standard_tests, which computes only 3 particles.

Since we did not have access to the Nsight Compute and Nsight Systems profilers, we could not generate a roofline model to determine whether our program is *compute-bound* or *memory-bound*. Instead, we improvised a manual approach. We replaced the expensive square root and division operations inside the bombardment phase with computationally lighter ones (swapping square roots for squares, and divisions for multiplications). This modification did not alter the memory access patterns but significantly reduced the computational cost. These few changes decreased the overall execution time of Test 2 @standard_tests from ~22 ms to just ~6 ms. We interpret this result as evidence that the kernel is heavily *compute-bound*.

*Bottleneck Solution:* One potential optimization is utilizing CUDA's fast reciprocal square root (`rsqrtf`). This would have allowed us to replace the expensive division and standard square root operations by converting the `energy / sqrtf(distance)` calculation into a much faster multiplication `energy * rsqrtf(distance)`.

Testing showed this optimization would drastically reduce the execution time of Test 2 @standard_tests from $~22$ms down to just $~7$ms. However, we did not implement this change, as the loss in precision caused the output to fail our correctness constraints.

== Performance Analysis

The program was executed on an NVIDIA RTX 6000 GPU. To test the system alongside the standard benchmarks provided for evaluation, we utilized the additional suite of 100 custom tests.

=== Standard Tests

#figure(
  table(
    columns: (auto, auto, auto, auto),
    align: (left, left, left, left),
    table.header([*Test Name*], [*Problem Size*], [*Time*], [*Speedup*]),

    [Test 2], [L=20k P=60k], [22.6 ms], [588.0x],
    [Test 7], [L=1M P=45k], [70.4 ms], [1581x],
    [Test 8], [L=100M P=3], [23.8 ms], [144.5x],
  ),
  caption: [Execution Time (CUDA) and Speedup (seq/CUDA) of the relevant Standard tests]
) <cuda-standard-table>

=== Custom Tests

This heat-map visualizes the execution times across the custom test suite:

#figure(
  image("images/cuda/cuda_scaling_heatmap.png", width: 100%),
  caption: [Heatmap visualizing CUDA execution times across different parameter configurations (logarithmic color scale).]
)

Next, we analyzed the tests located on the diagonal of the heat-map, where the `layer_size` and `num_particles` are equal (Problem Size N). By comparing the execution times of these specific tests between the CUDA version and the sequential baseline, we determined the performance speedup of the CUDA implementation.


#figure(
  image("images/cuda/custom_cuda_execution_time.pdf", width: 95%),
  caption: [CUDA execution time scaling (Log Scale) across problem sizes on diagonal.]
)

#figure(
  image("images/cuda/custom_speedup_chart.pdf", width: 95%),
  caption: [Speedup Factor (Seq/CUDA) across problem sizes on diagonal.]
)


The complexity of each step along this diagonal is exactly four times greater than the previous one, as we double both the layer size and the number of particles.

The sequential execution times are highly predictable: the execution time of the 4K test is exactly four times higher than that of the 2K test, and this proportional scaling holds true across all diagonal tests.

This predictability is crucial because it confirms that the escalating speedup observed in the CUDA version is not due to performance degradation in the sequential code at larger scales. Instead, it is driven purely by the increasing efficiency of the CUDA execution as the parallel workload grows.

The speedup keeps growing until the GPU's hardware resources become saturated. As demonstrated in the charts above, the scaling efficiency eventually levels off, stabilizing at a maximum speedup factor of approximately 2000x for the largest problem sizes.
]

#bibliography("refs.bib", title: "References")

#colbreak()

= Appendix

== Sequential Code Raw Profiling Logs

This section contains the raw terminal outputs generated by *Perf* and *Callgrind* during the sequential code analysis on the Test 2 @standard_tests workload.

#linebreak()

#grid(
  columns: (1fr, 1fr),
  gutter: 20pt,
  [
    #figure(
      ```text
      Performance counter stats for 'energy_storms_seq 20000 test_files/test_02_a30k_p20k_w1 ...':

            172,364,877      cache-references
              1,071,874      cache-misses    #    0.62% of all cache refs

             13.837158473 seconds time elapsed
             13.817500000 seconds user
              0.005998000 seconds sys
      ```,
      caption: [Perf terminal output showing cache metrics.]
    ) <app-perf-seq>
  ],
  [
    #figure(
      image("images/seq/callgrind-seq-image.png", width: 100%),
      caption: [Callgrind output detailing estimated instruction execution counts.]
    ) <app-callgrind-seq>
  ]
)

#linebreak()
#figure(
  ```c
  static void update( float *layer, int layer_size, int k, int pos, float energy ) {
      int distance = pos - k;
      if ( distance < 0 ) distance = - distance;                                     // 7,200,000,000 CEst
      distance = distance + 1;                                                                              // 2,400,000,000 CEst

      float atenuacion = sqrtf( (float)distance );                         // 9,600,000,000 CEst
      float energy_k = energy / layer_size / atenuacion;            // 14,400,000,000 CEst

      if ( energy_k >= THRESHOLD / layer_size || energy_k <= -THRESHOLD / layer_size ) // 9,600,000,048 CEst
          layer[k] = layer[k] + energy_k;                                                      // 4,800,000,000 CEst
  }

  void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions, float* layer, float* layer_copy) {
      int i, j, k;

      for( i=0; i<num_storms; i++ ) {                                                                       // 42 CEst

        // Bombardment Phase
        for( j=0; j<storms[i].size; j++ ) {                                                          // 360,084 CEst
              float energy = (float)storms[i].posval[j*2+1] * 1000;   // 840,000 CEst
              int position = storms[i].posval[j*2];                                           // 120,084 CEst

              for( k=0; k<layer_size; k++ ) {                                                               // 9,600,000,000 CEst
                  update( layer, layer_size, k, position, energy );
              }
          }

          // Relaxation Phase
          for( k=0; k<layer_size; k++ )                                                                      // 90,024 CEst
              layer_copy[k] = layer[k];                                                                          // 60,000 CEst
          for( k=1; k<layer_size-1; k++ )                                                                 // 90,105 CEst
              layer[k] = ( layer_copy[k-1] + layer_copy[k] + layer_copy[k+1] ) / 3; // 210,014 CEst

          // Maximum Search Phase
          for( k=1; k<layer_size-1; k++ ) {                                                             // 359,964 CEst
              if ( layer[k] > layer[k-1] && layer[k] > layer[k+1] ) {     // 482,988 CEst
                  if ( layer[k] > maximum[i] ) {                                                               // 25,642 CEst
                      maximum[i] = layer[k];                                                                          // 1,078 CEst
                      positions[i] = k;                                                                                        // 3,234 CEst
                  }
              }
          }
      }
  }
  ```,
  caption: [Instruction cycle estimates (CEst) mapped to the sequential code]
) <callgrind-cest>

== Bombardment Phase Optimized Code

#figure(
```c
static void update( float *layer, int layer_size, int k, int pos, float energy ) {

    int distance = pos - k;
    if ( distance < 0 ) distance = - distance;
    distance = distance + 1;

    float atenuacion = sqrtf( (float)distance );
    float energy_k = energy / layer_size / atenuacion;

    if ( energy_k >= THRESHOLD / layer_size || energy_k <= -THRESHOLD / layer_size )
        layer[k] = layer[k] + energy_k;
}

void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions, float* layer, float* layer_copy) {
    int i, j, k;
    for( i=0; i<num_storms; i++) {

        // Bombardment Phase
        for( j=0; j<storms[i].size; j++ ) {
            float energy = (float)storms[i].posval[j*2+1] * 1000;
            int position = storms[i].posval[j*2];

            for( k=0; k<layer_size; k++ ) {
                update( layer, layer_size, k, position, energy );
            }
        }

        // the rest of the code ...
```,
  caption: [Base version of the Bombardment phase Code]
) <bomb-phase-code-non-optimized>

#figure(
```c
static void update( float *layer, int layer_size, int k, int pos, float energy, float *sqrtf_table, float threshold ) {
    int distance = pos - k;
    if ( distance < 0 ) distance = - distance;
    distance = distance + 1;

    float energy_k = energy / sqrtf_table[distance];

    if ( energy_k >= threshold || energy_k <= -threshold )
        layer[k] = layer[k] + energy_k;
}

void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions, float* layer, float* layer_copy) {
    int i, j, k;
    float threshold = THRESHOLD / layer_size;

    float *sqrtf_table = malloc((layer_size + 1) * sizeof(float));
    sqrtf_table[0] = 0.0f;
    for (int d = 1; d <= layer_size; d++) {
        sqrtf_table[d] = sqrtf((float)d);
    }

    for( i=0; i<num_storms; i++) {
        // --- Bombardment phase
        for( j=0; j<storms[i].size; j++ ) {
            float energy = (float)storms[i].posval[j*2+1] * 1000 / layer_size;
            int position = storms[i].posval[j*2];

            for( k=0; k<layer_size; k++ ) {
                update( layer, layer_size, k, position, energy, sqrtf_table, threshold );
            }
        }
        // the rest of the code ...
```,
  caption: [Optimized version of the Bombardment phase Code]

) <bomb-phase-code-optimized>

== Additional MPI-OMP Speedup Analysis

#pad(x: -1cm, y: 0.5cm)[
  #grid(
    columns: (1fr, 1fr),
    gutter: 1.0em,

    image("images/mpi-omp/05c_efficiency_heatmap_ratio_1_4.png", width: 90%),
    image("images/mpi-omp/05c_efficiency_heatmap_ratio_1_8.png", width: 90%),
    image("images/mpi-omp/05c_efficiency_heatmap_ratio_1_16.png", width: 90%),
    image("images/mpi-omp/05c_efficiency_heatmap_ratio_1_32.png", width: 90%),
    image("images/mpi-omp/05c_efficiency_heatmap_ratio_1_64.png", width: 90%),
    image("images/mpi-omp/05c_efficiency_heatmap_ratio_1_128.png", width: 90%),
  )
]
