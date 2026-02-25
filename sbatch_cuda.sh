#!/bin/bash

#SBATCH --job-name=cuda_waves
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --gres=gpu:1

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:10:00

# Saves the output file into the directory 'slurm_cuda'


# %x = job name, %j = job ID
#SBATCH --output=slurm_cuda/%x_%j.md


# ==========================================
echo "# Title: CUDA v?"
echo ""
echo ""

# --- Compilation ---

echo "## Compilation "
echo ""
echo '```'

# --- Environment Setup ---
# Mettiamo il source qui dentro così l'output del custom environment finisce nel blocco di codice
source /home/guest/init-hpc.sh

# --- COMPILATION ---
echo "Compiling with architecture optimizations..."

make clean
make

echo '```'
echo ""

# --- TESTING SECTION ---
echo "## Testing"
echo ""

# Funcion to run a test and format the output in markdown
run_formatted_test() {
    local test_num=$1
    echo "**TEST$test_num Simulation:**"
    echo ""
    
    # Esegue il test 3 volte, wrappando ogni esecuzione nel blocco ```c
    for i in {1..3}; do
        echo '```c'
        make run_cuda_test_$test_num
        echo '```'
        echo ""
    done
}

run_last_test() {
    echo "**TEST9 (16) Simulation:**"
    echo ""
    
    echo '```c'
    make run_cuda_test_9_size_16
    echo '```'
    echo ""

    echo "**TEST9 (17) Simulation:**"
    echo ""

    echo '```c'
    make run_cuda_test_9_size_17
    echo '```'
    echo ""
}

# --- Execution ---
run_formatted_test 1
run_formatted_test 2
run_formatted_test 3
run_formatted_test 4
run_formatted_test 5
run_formatted_test 6
run_formatted_test 7
run_formatted_test 8
run_last_test
