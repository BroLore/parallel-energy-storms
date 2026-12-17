#!/bin/bash
#SBATCH --job-name=perf_profile
#SBATCH --nodes=1
#SBATCH --exclusive

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:30:00

# Saves the output file into 'testing/seq-testing/sbatch_results'
# %x = job name, %j = job ID
#SBATCH --output=sbatch_results/%x-%j.out

# --- Environment Setup ---
source /home/guest/init-hpc.sh

# --- Directory & Files Setup ---
# sbatch runs a copy of this script, so locate the repo from the submit dir
# (testing/seq-testing), not from the script's own path.
SEQ_DIR="${SLURM_SUBMIT_DIR}"
ROOT_DIR="$(cd "${SEQ_DIR}/../.." && pwd)"

# --- Compilation ---
echo "Compiling with architecture optimizations..."
make -C "${ROOT_DIR}" clean
make -C "${ROOT_DIR}" energy_storms_seq

# --- Execution ---
echo "Starting Simulation"
make -C "${ROOT_DIR}/testing" run_seq_perf_profile_test

