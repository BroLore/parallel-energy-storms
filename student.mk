# Specific Configuration for 4 Node cluster with AMD EPYC (Naples)

export OMP_NUM_THREADS=4
export OMP_PLACES=cores
export OMP_PROC_BIND=close
#export OMP_DISPLAY_ENV=true         # Useful for debugging in output logs

# --- MPI Run Flags ---
# --map-by ppr:1:numa:pe=4
#     ppr:1:numa  -> Place 1 MPI Rank on each NUMA node (Total 8 ranks per node).
#     pe=4        -> Reserve 4 cores for each MPI Rank (for its 4 OpenMP threads).
# --bind-to core  -> Pin the processes to physical cores so the OS doesn't move them.
# --report-bindings -> Prints the layout to the output file (proof it worked).
MPIRUN_FLAGS = --map-by ppr:1:numa:pe=4 --bind-to core #solo su leader board: --oversubscribe -np 32

# --- Compiler Flags ---

# -march=znver1: Tells GCC to generate code specifically for AMD EPYC (Naples).
# -O3:           Maximum optimization.
MPI_OMP_EXTRA_CFLAGS =  -O3 -march=znver1 -mtune=znver1 \
						-funroll-loops -ftree-vectorize \
					    -fno-trapping-math -fno-math-errno -ffinite-math-only \
						-fopt-info-vec-optimized 

SEQ_EXTRA_CFLAGS = -O3 -march=znver1 -mtune=znver1
#MPI_OMP_EXTRA_LIBS   =

# Flags for CUDA code
CUDA_EXTRA_CFLAGS = -O3
#CUDA_EXTRA_LIBS =