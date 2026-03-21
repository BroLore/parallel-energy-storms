#!/bin/bash

# Specific Configuration for 4 Node cluster with AMD EPYC (Naples)

#SBATCH --job-name=profile_mpi_omp_waves
#SBATCH --nodes=4                   # 4 Compute Nodes
#SBATCH --ntasks-per-node=8         # 8 MPI Ranks per node (1 per NUMA node)
#SBATCH --cpus-per-task=4           # 4 Cores per Rank (for OpenMP)            
#SBATCH --exclusive                 # Ensure no other jobs interfere with memory bandwidth

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:30:00

# Saves the output file into the directory 'slurm_mpi'
# %x = job name, %j = job ID
#SBATCH --output=sbatch_results/%x-%j.out

# --- Arguments Parameters ---
TEST_NUM=$1

# --- Environment Setup ---
source /home/guest/init-hpc.sh
NUM_ITERATIONS=20

# --- Directory & Files Setup ---
TEST_DIR="${SLURM_SUBMIT_DIR}"
ROOT_DIR="$(cd "${TEST_DIR}/.." && pwd)"

# --- Compilation ---
echo "Compiling with architecture optimizations..."
cd "${ROOT_DIR}"
make clean
make scorep_mpi_omp
    
# --- OpenMP Environment Settings ---
export OMP_NUM_THREADS=4
export OMP_PLACES=cores
export OMP_PROC_BIND=close

# --- Execution ---
echo "Starting Profiling Simulation for TEST $TEST_NUM"
cd "${TEST_DIR}"

make run_profile_mpi_omp_test_$TEST_NUM