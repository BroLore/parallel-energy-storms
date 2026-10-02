# **HPC Performance Analysis: Data Interpretation Guide**

This document provides a detailed walkthrough of the benchmark results generated for the particle simulation code. It explains how to read the graphs, the underlying mathematical formulas, and how the raw data was processed.

## **0\. Raw Data Source: The CSV File**

The analysis is driven by custom\_tests\_output.csv, which contains the raw execution traces. Each row represents a single simulation run with specific parameters.

### **Data Columns**

* **total_cores (**$p$**):** The number of processing units used (MPI ranks $\\times$ OpenMP threads).  
* **layer_size (**$L$**):** The spatial complexity/size of the simulation grid.  
* **num_particles (**$N$**):** The total number of particles simulated.  
* **time (**$T$**):** The execution time in seconds.

### **Experimental Setup & Hardware Boundaries**

The test cases were specifically designed to probe the hierarchy of modern HPC architectures. Understanding these transitions is key to interpreting the performance "shocks" in the plots:

1. **1 Core (Absolute Baseline):** 1 Rank $\\times$ 1 OMP. Pure serial execution used to calculate absolute speedup.  
2. **4 Cores (NUMA Boundary):** 1 Rank $\\times$ 4 OMP. Performance here is driven by pure shared-memory access within a single NUMA domain.  
3. **8 Cores:** 1 Node $\\times$ 2 Ranks $\\times$ 4 OMP.  
4. **16 Cores (Socket Boundary):** 1 Node $\\times$ 4 Ranks $\\times$ 4 OMP. This typically fills exactly one CPU socket. Performance dips here often indicate Inter-socket QPI/UPI bus overhead.  
5. **32 Cores (Node Boundary):** 1 Node $\\times$ 8 Ranks $\\times$ 4 OMP. This is the limit of running on a single physical server. Moving past this point forces communication over the network fabric.  
6. **64 Cores (Inter-Node):** 2 Nodes $\\times$ 8 Ranks $\\times$ 4 OMP. Tests efficiency across the high-speed interconnect.  
7. **128 Cores (Max Cluster Scale):** 4 Nodes $\\times$ 8 Ranks $\\times$ 4 OMP. The ultimate test of global synchronization and MPI collective performance.

## **2\. Weak Scaling: Execution Time & Workload Data**

**Concept:** Gustafson's Law. It suggests that as long as the workload increases with the processor count, the parallel efficiency can remain high.

### **Weak Scaling Data Selection**

In our analysis, we maintain a constant **workload per core of 8,192 particles** while keeping the layer\_size fixed at **1,048,576**. The specific data points extracted from the CSV to generate the Weak Scaling plots are:

| Total Cores (p) | Problem Size (N) | Calculation (8192×p) |
| :---- | :---- | :---- |
| **1 Core** | 8,192 | $8,192 \\times 1$ |
| **4 Cores** | 32,768 | $8,192 \\times 4$ |
| **8 Cores** | 65,536 | $8,192 \\times 8$ |
| **16 Cores** | 131,072 | $8,192 \\times 16$ |
| **32 Cores** | 262,144 | $8,192 \\times 32$ |
| **64 Cores** | 524,288 | $8,192 \\times 64$ |
| **128 Cores** | 1,048,576 | $8,192 \\times 128$ |

### **The Formula**

For weak scaling, efficiency is defined by how much longer it takes to solve a problem that is $p$ times larger using $p$ times more resources:  
$$\\text{Efficiency (Weak) } (E\_p) \= \\frac{T\_1}{T\_p}$$$$\\text{Scaled Speedup} \= p \\times E\_p$$

### **Interpretation**

* **Ideal:** $T\_1 \\approx T\_p$. The execution time should be a flat horizontal line.  
* **Sub-linear Scaling:** If $T\_p \> T\_1$, it indicates that the communication overhead $C(p)$ is non-negligible. Note the jump in time at the **Node Boundary (32 cores)** where data must leave the physical machine to reach the other 96 cores.

## **1\. Strong Scaling: Speedup Across Problem Sizes**

**Concept:** Amdahl's Law. It predicts the maximum theoretical speedup when the problem size is fixed.

### **The Formula**

$$\\text{Speedup } (S\_p) \= \\frac{T\_1}{T\_p}$$

### **Interpretation**

* **Diagonal Dashed Line:** Represents $S\_p \= p$ (Linear Speedup).  
* **Results:** Large workloads (1M particles) minimize the impact of the serial fraction $s$ in Amdahl's Law: $S\_p \= \\frac{1}{s \+ \\frac{1-s}{p}}$.

## **3\. & 4\. Scaling Efficiency**

**Concept:** Efficiency measures the utilization of the hardware resources.

### **The Formula**

$$\\text{Efficiency } (E\_p) \= \\frac{S\_p}{p} \= \\frac{T\_1}{p \\cdot T\_p}$$

### **Interpretation**

* **Value of 1.0:** Perfect utilization.  
* **Value \> 1.0 (Super-linear):** Often caused by the **L3 Cache effect**. In the **4 to 16 core** tests, the problem is partitioned so small that it fits entirely in the CPU cache, eliminating RAM latency and causing efficiency to spike above 1.0.

## **5, 6, & 7\. Speedup Heatmaps**

**Concept:** Multidimensional analysis of the speedup factor across the parameter space $(L, N)$.

### **Calculation Method**

$$\\text{Heatmap Value} \= \\frac{\\text{Average } T\_{\\text{baseline}}(L\_i, N\_j)}{\\text{Average } T\_{\\text{target}}(L\_i, N\_j)}$$

* **Total Speedup:** Baseline \= 1 core, Target \= 128 cores.  
* **Inter-Node:** Baseline \= 32 cores (1 node), Target \= 128 cores (4 nodes).  
* **Intra-Node:** Baseline \= 1 core, Target \= 32 cores (1 node).