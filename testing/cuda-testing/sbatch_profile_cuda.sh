#!/bin/bash

#SBATCH --job-name=profile_cuda
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --gres=gpu:1
#SBATCH --qos=students_limit
#SBATCH --time=00:30:00
#SBATCH --output=slurm_cuda/profile_cuda_job_%j.out
#SBATCH --error=slurm_cuda/profile_cuda_job_%j.err

# --- Path Setup ---
# sbatch runs a copy of this script, so locate the repo from the submit dir
# (testing/cuda-testing), not from the script's own path.
SCRIPT_DIR="${SLURM_SUBMIT_DIR:-$PWD}"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
BIN="${ROOT_DIR}/energy_storms_cuda"
TF="${ROOT_DIR}/testing/test_files"

# --- Environment Setup ---
mkdir -p "${SCRIPT_DIR}/slurm_cuda"
source /home/guest/init-hpc.sh

# --- Compilation ---
make -C "${ROOT_DIR}" clean
make -C "${ROOT_DIR}" energy_storms_cuda

# --- Profiling Test 2 ---
nsys profile \
    --trace=cuda,osrt \
    --stats=true \
    --force-overwrite=true \
    -o "${SCRIPT_DIR}/slurm_cuda/test_2_profile_${SLURM_JOB_ID}" \
    "${BIN}" 20000 \
        "${TF}/test_02_a30k_p20k_w1" \
        "${TF}/test_02_a30k_p20k_w2" \
        "${TF}/test_02_a30k_p20k_w3" \
        "${TF}/test_02_a30k_p20k_w4" \
        "${TF}/test_02_a30k_p20k_w5" \
        "${TF}/test_02_a30k_p20k_w6"

# --- Profiling Test 7 ---
nsys profile \
    --trace=cuda,osrt \
    --stats=true \
    --force-overwrite=true \
    -o "${SCRIPT_DIR}/slurm_cuda/test_7_profile_${SLURM_JOB_ID}" \
    "${BIN}" 1000000 \
        "${TF}/test_07_a1M_p5k_w1" \
        "${TF}/test_07_a1M_p5k_w2" \
        "${TF}/test_07_a1M_p5k_w3" \
        "${TF}/test_07_a1M_p5k_w4"
