#!/bin/bash
#SBATCH --job-name=cuda_waves

#SBATCH --nodes=1               # Request 1 node (-N 1)
#SBATCH --ntasks=1              # Request 1 task (-n 1)
#SBATCH --cpus-per-task=1       # 1 CPU core for the main process
#SBATCH --qos=students_limit
#SBATCH --time=00:10:00

# This saves the output file into the directory 'slurm_cuda'
# %x = job name, %j = job ID
#SBATCH --output=slurm_cuda/%x-%j.out

#SBATCH --gres=gpu:1

source /home/guest/init-hpc.sh
make run_cuda