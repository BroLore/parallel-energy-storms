# Title: CUDA v?


## Compilation 

```
==================================================
   Custom OpenMPI Environment Loaded
==================================================
MPI_HOME: /home/guest/openmpi-4.1.6
mpicc is: /home/guest/openmpi-4.1.6/bin/mpicc
Version:  mpirun (Open MPI) 4.1.6
Compiling with architecture optimizations...
rm -rf energy_storms_seq energy_storms_mpi_omp energy_storms_cuda energy_storms_core.o energy_storms_mpi_omp_core.o energy_storms_cuda_core.o
gcc   -c energy_storms_core.c -lm -o energy_storms_core.o
gcc   energy_storms_seq.c energy_storms_core.o -lm -o energy_storms_seq
mpicc  -fopenmp -O3 -march=native -c energy_storms_mpi_omp_core.c -lm  -o energy_storms_mpi_omp_core.o
energy_storms_mpi_omp_core.c: In function ‘core’:
energy_storms_mpi_omp_core.c:63:5: warning: ignoring return value of ‘posix_memalign’ declared with attribute ‘warn_unused_result’ [-Wunused-result]
   63 |     posix_memalign((void**)&layer_chunk,      64, chunk_size * sizeof(float));
      |     ^~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
energy_storms_mpi_omp_core.c:64:5: warning: ignoring return value of ‘posix_memalign’ declared with attribute ‘warn_unused_result’ [-Wunused-result]
   64 |     posix_memalign((void**)&layer_chunk_copy, 64, chunk_size * sizeof(float));
      |     ^~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
energy_storms_mpi_omp_core.c:73:5: warning: ignoring return value of ‘posix_memalign’ declared with attribute ‘warn_unused_result’ [-Wunused-result]
   73 |     posix_memalign((void**)&particles_array, 64, max_storm_size * sizeof(Particles));
      |     ^~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
energy_storms_mpi_omp_core.c:78:5: warning: ignoring return value of ‘posix_memalign’ declared with attribute ‘warn_unused_result’ [-Wunused-result]
   78 |     posix_memalign((void**)&sqrt_table, 64, table_size * sizeof(float));
      |     ^~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
mpicc  -fopenmp -O3 -march=native energy_storms_mpi_omp.c energy_storms_mpi_omp_core.o -lm  -o energy_storms_mpi_omp
nvcc -arch=sm_75  -O3 -c energy_storms_cuda_core.cu -lm  -o energy_storms_cuda_core.o
nvcc -arch=sm_75  -O3 energy_storms_cuda.cpp energy_storms_cuda_core.o -lm  -o energy_storms_cuda
```

## Testing

**TEST1 Simulation:**

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_01_a35_p8_w1 test_files/test_01_a35_p7_w2 test_files/test_01_a35_p5_w3 test_files/test_01_a35_p8_w4

Time: 0.004696
Result: 14 19098.357422 14 24859.306641 10 30043.429688 3 54815.644531
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_01_a35_p8_w1 test_files/test_01_a35_p7_w2 test_files/test_01_a35_p5_w3 test_files/test_01_a35_p8_w4

Time: 0.004540
Result: 14 19098.357422 14 24859.306641 10 30043.429688 3 54815.644531
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_01_a35_p8_w1 test_files/test_01_a35_p7_w2 test_files/test_01_a35_p5_w3 test_files/test_01_a35_p8_w4

Time: 0.004614
Result: 14 19098.357422 14 24859.306641 10 30043.429688 3 54815.644531
```

**TEST2 Simulation:**

```c
srun -N 1 -n 1 ./energy_storms_cuda 20000 test_files/test_02_a30k_p20k_w1 test_files/test_02_a30k_p20k_w2 test_files/test_02_a30k_p20k_w3 test_files/test_02_a30k_p20k_w4 test_files/test_02_a30k_p20k_w5 test_files/test_02_a30k_p20k_w6

Time: 0.026591
Result: 17197 1654.755371 17223 3274.642822 17229 5727.363770 17222 8155.511230 15849 11403.597656 15924 14647.188477
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20000 test_files/test_02_a30k_p20k_w1 test_files/test_02_a30k_p20k_w2 test_files/test_02_a30k_p20k_w3 test_files/test_02_a30k_p20k_w4 test_files/test_02_a30k_p20k_w5 test_files/test_02_a30k_p20k_w6

Time: 0.027431
Result: 17197 1654.755371 17223 3274.642822 17229 5727.363770 17222 8155.511230 15849 11403.597656 15924 14647.188477
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20000 test_files/test_02_a30k_p20k_w1 test_files/test_02_a30k_p20k_w2 test_files/test_02_a30k_p20k_w3 test_files/test_02_a30k_p20k_w4 test_files/test_02_a30k_p20k_w5 test_files/test_02_a30k_p20k_w6

Time: 0.027528
Result: 17197 1654.755371 17223 3274.642822 17229 5727.363770 17222 8155.511230 15849 11403.597656 15924 14647.188477
```

**TEST3 Simulation:**

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_03_a20_p4_w1

Time: 0.004510
Result: 10 12966.631836
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_03_a20_p4_w1

Time: 0.004549
Result: 10 12966.631836
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_03_a20_p4_w1

Time: 0.004422
Result: 10 12966.631836
```

**TEST4 Simulation:**

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_04_a20_p4_w1

Time: 0.004440
Result: 16 12966.632812
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_04_a20_p4_w1

Time: 0.004556
Result: 16 12966.632812
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_04_a20_p4_w1

Time: 0.004439
Result: 16 12966.632812
```

**TEST5 Simulation:**

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_05_a20_p4_w1

Time: 0.004677
Result: 9 12829.288086
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_05_a20_p4_w1

Time: 0.004596
Result: 9 12829.288086
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_05_a20_p4_w1

Time: 0.004481
Result: 9 12829.288086
```

**TEST6 Simulation:**

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_06_a20_p4_w1

Time: 0.004504
Result: 16 12829.288086
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_06_a20_p4_w1

Time: 0.004392
Result: 16 12829.288086
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 20 test_files/test_06_a20_p4_w1

Time: 0.004402
Result: 16 12829.288086
```

**TEST7 Simulation:**

```c
srun -N 1 -n 1 ./energy_storms_cuda 1000000 test_files/test_07_a1M_p5k_w1 test_files/test_07_a1M_p5k_w2 test_files/test_07_a1M_p5k_w3 test_files/test_07_a1M_p5k_w4

Time: 0.083621
Result: 507805 12177.073242 400548 23157.617188 511786 34230.769531 511786 44824.339844
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 1000000 test_files/test_07_a1M_p5k_w1 test_files/test_07_a1M_p5k_w2 test_files/test_07_a1M_p5k_w3 test_files/test_07_a1M_p5k_w4

Time: 0.083505
Result: 507805 12177.073242 400548 23157.617188 511786 34230.769531 511786 44824.339844
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 1000000 test_files/test_07_a1M_p5k_w1 test_files/test_07_a1M_p5k_w2 test_files/test_07_a1M_p5k_w3 test_files/test_07_a1M_p5k_w4

Time: 0.083659
Result: 507805 12177.073242 400548 23157.617188 511786 34230.769531 511786 44824.339844
```

**TEST8 Simulation:**

```c
srun -N 1 -n 1 ./energy_storms_cuda 100000000 test_files/test_08_a100M_p1_w1 test_files/test_08_a100M_p1_w2 test_files/test_08_a100M_p1_w3

Time: 0.707215
Result: 10 0.000080 658423 0.000081 658423 0.000078
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 100000000 test_files/test_08_a100M_p1_w1 test_files/test_08_a100M_p1_w2 test_files/test_08_a100M_p1_w3

Time: 0.703766
Result: 10 0.000080 658423 0.000081 658423 0.000078
```

```c
srun -N 1 -n 1 ./energy_storms_cuda 100000000 test_files/test_08_a100M_p1_w1 test_files/test_08_a100M_p1_w2 test_files/test_08_a100M_p1_w3

Time: 0.708124
Result: 10 0.000080 658423 0.000081 658423 0.000078
```

**TEST9 (16) Simulation:**

```c
srun -N 1 -n 1 ./energy_storms_cuda 16 test_files/test_09_a16-17_p3_w1

Time: 0.004578
Result: 15 241.892746
```

**TEST9 (17) Simulation:**

```c
srun -N 1 -n 1 ./energy_storms_cuda 17 test_files/test_09_a16-17_p3_w1

Time: 0.004273
Result: 15 193.299606
```

