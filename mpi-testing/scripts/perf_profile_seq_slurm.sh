#!/bin/bash
#SBATCH --job-name=perf_profile
#SBATCH --nodes=1
#SBATCH --exclusive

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
ROOT_DIR="$(cd "${TEST_DIR}/.." && pwd)"

# --- Compilation ---
echo "Compiling with architecture optimizations..."
cd "${ROOT_DIR}"
make clean
make

# --- Execution ---
echo "Starting Simulation"
cd "${TEST_DIR}"

make run_seq_perf_profile_test_2