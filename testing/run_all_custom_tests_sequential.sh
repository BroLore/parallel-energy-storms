#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN_SCRIPT="${SCRIPT_DIR}/run_cuda_custom_tests_slurm.sh"
PARSER_SCRIPT="${SCRIPT_DIR}/pythony.py"
POLL_INTERVAL="${POLL_INTERVAL:-15}"

ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

make -C "$ROOT_DIR" clean
make -C "$ROOT_DIR" -j$(nproc)

# 1. Usa il path assoluto per il file condiviso
RAW_FILE="${SCRIPT_DIR}/csv_results/custom_test_results.raw"

if [[ ! -x "$RUN_SCRIPT" && ! -f "$RUN_SCRIPT" ]]; then
    echo "ERROR: Missing Slurm run script: $RUN_SCRIPT" >&2
    exit 1
fi

if [[ ! -f "$PARSER_SCRIPT" ]]; then
    echo "ERROR: Missing parser script: $PARSER_SCRIPT" >&2
    exit 1
fi

if [[ $# -eq 0 ]]; then
    tests=({1..100})
else
    tests=("$@")
fi

# 2. Prepara la cartella e svuota il file dei risultati all'inizio della run
mkdir -p "${SCRIPT_DIR}/csv_results"
> "$RAW_FILE"

echo "# Sequential run started"
echo "# Tests: ${tests[*]}"
echo "# Poll interval: ${POLL_INTERVAL}s"
for test_num in "${tests[@]}"; do
    if ! [[ "$test_num" =~ ^([1-9]|[1-9][0-9]|100)$ ]]; then
        echo "ERROR: Invalid test number '$test_num'. Supported values: 1..100" >&2
        exit 1
    fi

    # Cerca la cartella usando il path corretto
    cartella_reale=$(ls -d "${SCRIPT_DIR}/custom_test_files/test_${test_num}_"* 2>/dev/null | head -n 1)
    
    if [[ -z "$cartella_reale" ]]; then
        echo "ERROR: Impossibile trovare la cartella per il test $test_num in ${SCRIPT_DIR}/custom_test_files/" >&2
        continue
    fi
    
    test_dir=$(basename "$cartella_reale") # Estrae solo es: 'test_1_l2048_p512'
    


    echo
    echo "=================================================="
    echo "# Submitting test ${test_num}"
    
    # Passiamo il file (che ora è un path assoluto) al worker
    for block_size in 64 128 256 512 1024; do 
        submit_output=$(sbatch --parsable --export=ALL "$RUN_SCRIPT" "$test_num" "$test_dir" "$RAW_FILE" "$block_size")
        job_id="${submit_output%%;*}"


        if [[ -z "$job_id" ]]; then
            echo "ERROR: Could not parse job id from sbatch output: '$submit_output'" >&2
            exit 1
        fi

        echo "# Submitted job id: ${job_id}"
        echo "# Waiting for job ${job_id} to leave queue..."

        while squeue -h -j "$job_id" | grep -q .; do
            sleep "$POLL_INTERVAL"
        done
        
        echo "# Job ${job_id} completed"
    done    
    # (OPZIONALE) Se il tuo python script processa l'intero file, potrebbe
    # aver senso spostare queste due righe FUORI dal ciclo for, alla fine.
    # echo "# Parsing ${RAW_FILE##*/}"
    # python3 "$PARSER_SCRIPT" --raw-file "$RAW_FILE"
done

echo
echo "# Sequential run finished"