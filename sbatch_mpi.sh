#!/bin/bash

# Specific Configuration for 4 Node cluster with AMD EPYC (Naples)

#SBATCH --job-name=mpi_waves
#SBATCH --nodes=4                   # 4 Compute Nodes
#SBATCH --ntasks-per-node=8         # 8 MPI Ranks per node (1 per NUMA node)
#SBATCH --cpus-per-task=4           # 4 Cores per Rank (for OpenMP)            
#SBATCH --exclusive                 # Ensure no other jobs interfere with memory bandwidth

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:1:00

# Saves the output file into the directory 'slurm_mpi'
# %x = job name, %j = job ID
#SBATCH --output=slurm_mpi/%x-%j.out

# --- Environment Setup ---
source /home/guest/init-hpc.sh

# --- Compilation ---
echo "Compiling with architecture optimizations..."
make clean
make

# --- OpenMP Environment Settings ---
export OMP_NUM_THREADS=4
export OMP_PLACES=cores
export OMP_PROC_BIND=close
#export OMP_DISPLAY_ENV=true         # Useful for debugging in output logs

# --- Execution ---
echo "Starting Simulation via Makefile..."

make run_mpi
make run_mpi
make run_mpi
make run_mpi
make run_mpi