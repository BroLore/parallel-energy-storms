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

# --- Environment Setup ---
mkdir -p slurm_cuda
source /home/guest/init-hpc.sh

# --- Compilation ---
cd ..
make clean
make energy_storms_cuda

# --- Profiling Test 2 ---
cd testing
nsys profile \
    --trace=cuda,osrt \
    --stats=true \
    --force-overwrite=true \
    -o slurm_cuda/test_2_profile_${SLURM_JOB_ID} \
    ../energy_storms_cuda 20000 \
        ../test_files/test_02_a30k_p20k_w1 \
        ../test_files/test_02_a30k_p20k_w2 \
        ../test_files/test_02_a30k_p20k_w3 \
        ../test_files/test_02_a30k_p20k_w4 \
        ../test_files/test_02_a30k_p20k_w5 \
        ../test_files/test_02_a30k_p20k_w6

# --- Profiling Test 7 ---
nsys profile \
    --trace=cuda,osrt \
    --stats=true \
    --force-overwrite=true \
    -o slurm_cuda/test_7_profile_${SLURM_JOB_ID} \
    ../energy_storms_cuda 1000000 \
        ../test_files/test_07_a1M_p5k_w1 \
        ../test_files/test_07_a1M_p5k_w2 \
        ../test_files/test_07_a1M_p5k_w3 \
        ../test_files/test_07_a1M_p5k_w4 \