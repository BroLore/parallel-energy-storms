#!/bin/bash

#SBATCH --job-name=cuda_waves
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --gres=gpu:1

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:10:00

# --- Simulation Settings ---
num_iterations=1000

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

# --- Variables ---

output_file="out.txt"
rm -f $output_file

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
    local block_size=$2
    # Esegue il test 3 volte per avere una media più affidabile
    make run_cuda_test_$test_num BLOCK_SIZE=$block_size NUM_ITERATIONS=$num_iterations    
}
run_simulation() {
    local block_size=$1
    local test_num=$2
    OUTPUT=$(run_formatted_test $test_num $block_size 2>&1)
    echo "$OUTPUT"
    OUTPUT_PULITO=$(echo "$OUTPUT" | tr '"' "'")
    #echo "Block Size: $block_size, Test: $test_num, Output: $OUTPUT_PULITO"
    echo "H $block_size $test_num" >> $output_file
    echo "$OUTPUT_PULITO" >> $output_file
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

for block_size in 16 32 64 128 256 512 1024; do
    
    run_simulation $block_size 2 
    #run_simulation $block_size 8
done

# --- Execution ---
#run_formatted_test 1 $1
#run_formatted_test 2 $1
#run_formatted_test 3 $1
#run_formatted_test 4 $1
#run_formatted_test 5 $1
#run_formatted_test 6 $1
#run_formatted_test 7 $1
#run_formatted_test 8 $1