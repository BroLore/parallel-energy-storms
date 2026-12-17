#!/bin/bash
#SBATCH --job-name=perf_profile
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=8
#SBATCH --cpus-per-task=4

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:30:00

# Saves the output file into the directory 'slurm_mpi'
# %x = job name, %j = job ID
#SBATCH --output=sbatch_results/%x-%j.out

# --- Environment Setup ---
source /home/guest/init-hpc.sh

# --- Directory & Files Setup ---
TEST_DIR="${SLURM_SUBMIT_DIR}"
ROOT_DIR="$(cd "${TEST_DIR}/../.." && pwd)"

# --- Compilation ---
echo "Compiling with architecture optimizations..."
cd "${ROOT_DIR}"
make clean
make energy_storms_mpi_omp
    
# --- OpenMP Environment Settings ---
export OMP_NUM_THREADS=4
export OMP_PLACES=cores
export OMP_PROC_BIND=close

# --- Execution ---
echo "Starting Simulation"
make -C "${ROOT_DIR}/testing" run_perf_profile_test_heavy
