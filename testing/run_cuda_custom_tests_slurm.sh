#!/bin/bash
################################################################################
# CUDA Energy Storms Benchmark - Slurm Batch Script (Custom Tests)
################################################################################

# --- Slurm Resource Allocation ---
#SBATCH --job-name=cuda_waves
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --gres=gpu:1

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:10:00
#SBATCH --output=slurm_cuda/%x_%j.out

# set -e fa terminare lo script al primo errore. -u vieta variabili non inizializzate.
set -euo pipefail

# 1. Definisci SUBITO le directory (usa PWD come fallback se testato fuori da sbatch)
SCRIPT_DIR="${SLURM_SUBMIT_DIR:-$PWD}"  
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# 2. Assegna gli argomenti passati da sbatch
test_num=$1
test_dir=$2
raw_file=$3 # Riceve il path assoluto dal coordinatore
block_size=$4 # Riceve il block size dal coordinatore

NUM_ITERATIONS=5 # Puoi anche passarlo come argomento se vuoi renderlo dinamico

# 3. Estrai LAYER_SIZE e NUM_PARTICLES in modo sicuro
if [[ "$test_dir" =~ l([0-9]+)_p([0-9]+) ]]; then
    LAYER_SIZE="${BASH_REMATCH[1]}"
    NUM_PARTICLES="${BASH_REMATCH[2]}"
else
    echo "ERROR: Directory name '$test_dir' non contiene i valori l_ e p_" >&2
    exit 1
fi

echo "# Preparazione test_num=$test_num | LAYER_SIZE=$LAYER_SIZE | NUM_PARTICLES=$NUM_PARTICLES"

# --- Environment Setup ---
source /home/guest/init-hpc.sh
mkdir -p "${ROOT_DIR}/testing/slurm_cuda"

# --- Esecuzione Test ---
run_formatted_test() {
    local l_size=$1
    local n_parts=$2
    local t_dir=$3
    local num_iterations=$4
    local block_size=$5
    if ! [[ "$test_num" =~ ^([1-9]|[1-9][0-9]|100)$ ]]; then
        echo "Unsupported TEST_NUM=$test_num. Supported values: 1..100" >&2
        exit 1
    fi
    
    # Costruiamo l'array dei file usando il percorso ASSOLUTO (ROOT_DIR) e nullglob
    shopt -s nullglob
    # Ho rimesso "test_*" come avevi chiesto all'inizio per sicurezza, 
    # ma se vuoi prendere TUTTI i file a prescindere dal nome, usa solo "*"
    files=("${ROOT_DIR}/testing/custom_test_files/${t_dir}/test_"*)
    shopt -u nullglob
    
    # Controllo che i file esistano davvero prima di lanciare srun
    if [ ${#files[@]} -eq 0 ]; then
        echo "ERROR: Nessun file trovato nel percorso ${ROOT_DIR}/testing/custom_test_files/${t_dir}/" >&2
        exit 1
    fi
    
    srun -N 1 -n 1 "${ROOT_DIR}/energy_storms_cuda" "$l_size" "$block_size" "$NUM_ITERATIONS" "${files[@]}"
}

# 4. Esegui e cattura l'output
# Spegniamo momentaneamente "set -e" così se srun va in errore possiamo catturarlo
set +e 
OUTPUT=$(run_formatted_test "$LAYER_SIZE" "$NUM_PARTICLES" "$test_dir" "$NUM_ITERATIONS" "$block_size" 2>&1)
EXIT_CODE=$?
set -e # Riaccendiamo il controllo errori

echo "$OUTPUT" # Stampalo nei log di Slurm (i file .out) per debug

# Se srun ha fallito, lo scriviamo nel file e usciamo
if [ $EXIT_CODE -ne 0 ]; then
    echo "ERROR: Il comando srun è fallito per il test $test_num. Controlla i file .out" >&2
    echo "H $test_num $LAYER_SIZE $NUM_PARTICLES $block_size" >> "$raw_file"
    echo "ERROR: RUN FAILED" >> "$raw_file"
    exit 1
fi
# 5. Scrivi i risultati sul file raw condiviso (solo in caso di successo)
OUTPUT_PULITO=$(echo "$OUTPUT" | tr '"' "'")

# Header del test (H <test_num> <layer_size> <num_particles> <block_size>)
echo "H $test_num $LAYER_SIZE $NUM_PARTICLES $block_size" >> "$raw_file"
# Risultato formattato
echo "$OUTPUT_PULITO" >> "$raw_file"