#!/usr/bin/env python3
"""
CUDA Energy Storms Test Results Parser

Parses raw test output from Slurm jobs, validates results against expected values,
and computes statistics (mean, stddev, fail rate) for each block size and test combination.
"""

import csv
import argparse
import re
import statistics
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
RESULTS_DIR = BASE_DIR / "csv_results"

# Dictionary to store parsed timing data: {(block_size, test): [times]}
data = {}

# Expected results for each test: {test_num: [(max_pos, max_energy), ...]}
# Used for correctness validation with tolerance of 0.0001
expected = {
    '1'  : [(14, 19098.357422), (14, 24859.306641), (10, 30043.429688), (3, 54815.644531)],
    '2'  : [(17197, 1654.755371), (17223, 3274.642578), (17229, 5727.363281), (17222, 8155.511230), (15849, 11403.597656), (15924, 14647.188477)],
    '3'  : [(10, 12966.631836)],
    '4'  : [(16, 12966.632812)],
    '5'  : [(9, 12829.288086)],
    '6'  : [(16, 12829.288086)],
    '7'  : [(507805, 12177.071289), (400548, 23157.615234), (511786, 34230.769531), (511786, 44824.339844)],
    '8'  : [(10, 0.000080), (658423, 0.000081), (658423, 0.000078)],
    '9'  : [(5, 189.004868)],
    '10' : [(15, 193.299606)],
}

def get_latest_raw_results_file():
    """
    Find the most recent raw results file based on job ID.
    
    Returns:
        tuple: (Path to raw file, test_num as string)
    
    Raises:
        FileNotFoundError: If no matching raw results file is found
    """
    candidates = []
    for path in RESULTS_DIR.glob("test_*_results_*.raw"):
        match = re.match(r"test_(\d+)_results_(\d+)\.raw$", path.name)
        if match:
            test_num = match.group(1)
            job_id = int(match.group(2))
            candidates.append((job_id, test_num, path))

    if candidates:
        # Sort by job ID (chronological order) and return the latest
        candidates.sort(key=lambda item: item[0])
        return candidates[-1][2], candidates[-1][1]

    raise FileNotFoundError(
        f"No raw results found in {RESULTS_DIR}. Expected test_<test>_results_<jobid>.raw"
    )


def parse_test_and_job_from_filename(raw_file_path):
    """
    Extract test number and job id from file name.

    Expected format: test_<test>_results_<jobid>.raw
    """
    match = re.match(r"test_(\d+)_results_(\d+)\.raw$", raw_file_path.name)
    if not match:
        raise ValueError(
            f"Invalid raw file name '{raw_file_path.name}'. Expected test_<test>_results_<jobid>.raw"
        )
    return match.group(1), match.group(2)


def result_parser(raw_results_file, test_num, job_id):
    """
    Parse raw test results and validate correctness.
    
    Raw file format:
        H <block_size> <test>         # Header line
        T <time>                       # Timing line
        Result: <pos> <energy> ...     # Result validation line
    
    Args:
        raw_results_file: Path to the .raw results file
        test_num: Test number as string
        job_id: Slurm job ID as string
    
    Returns:
        dict: Fail counter {(block_size, test): fail_count}
    """
    fail_counter = {}  # Tracks failed test runs per (block_size, test) pair
    output_csv = RESULTS_DIR / f"test_{test_num}_results_{job_id}.csv"
    
    with open(raw_results_file, 'r') as raw, open(output_csv, 'w') as csv:
        block_size, test = None, None
        csv.write("Block_Size,Test,Time\n")
        
        for row in raw.readlines():
            # Flag to track if ANY value in the current Result line mismatches
            # (counts at most 1 fail per Result line, not per individual value)
            has_mismatch = False

            tokens = row.split()
            if not tokens: continue
            
            # H line: sets current block_size and test context
            if tokens[0] == 'H':
                block_size = tokens[1]
                test       = tokens[2]
            
            # T line: records execution time for current (block_size, test)
            elif tokens[0] == 'T':
                tempo = tokens[1]
                csv.write(f"{block_size},{test},{tempo}\n")
            
            # Result line: validates correctness of computed results
            # Format: Result: <pos1> <energy1> <pos2> <energy2> ...
            elif tokens[0] == 'Result:':
                res = []
                # Parse all (position, energy) pairs from the line
                for i in range(1, len(tokens), 2):
                    res.append((int(tokens[i]), float(tokens[i+1])))
                
                # Check each result against expected values
                for i, r in enumerate(res):
                    if r[0] == expected[test][i][0] and abs(r[1] - expected[test][i][1]) <= 0.0001:
                        continue  # Match within tolerance
                    else:
                        has_mismatch = True  # Any mismatch marks the entire test as failed

                # Count at most ONE fail per Result line, even if multiple values mismatch
                if has_mismatch:
                    fail_counter[(block_size, test)] = fail_counter.get((block_size, test), 0) + 1 
    
    return fail_counter

def csv_builder(raw_results_file_path=None):
    """
    Main processing function: parse raw results, compute statistics, and print summary.
    
    Workflow:
        1. Find latest raw results file (or use provided path) and extract test number and job ID
        2. Parse and validate results (creates CSV)
        3. Load CSV and compute mean, stddev, fail percentage
        4. Print summary statistics for each (block_size, test) combination
    """
    if raw_results_file_path is None:
        raw_results_file, test_num = get_latest_raw_results_file()
        job_id = re.search(r"results_(\d+)\.raw$", raw_results_file.name).group(1)
    else:
        raw_results_file = Path(raw_results_file_path)
        if not raw_results_file.exists():
            raise FileNotFoundError(f"Raw file not found: {raw_results_file}")
        test_num, job_id = parse_test_and_job_from_filename(raw_results_file)

    print(f"Parsing raw results from: {raw_results_file.name}")

    # Parse raw file and track validation failures
    fail_counter = result_parser(raw_results_file, test_num, job_id)

    # Read generated CSV and aggregate timing data
    output_csv = RESULTS_DIR / f"test_{test_num}_results_{job_id}.csv"
    with open(output_csv, newline='') as csvfile:
        reader = csv.DictReader(csvfile)
        
        # Group all timing samples by (block_size, test)
        for row in reader:
            key = (row["Block_Size"], row["Test"])
            if key not in data.keys():
                data[key] = []
            data[key].append(float(row["Time"]))
        
        mean = {}
        stddev = {}

        # Compute statistics for each configuration
        for key, valori in data.items():
            mean[key] = statistics.fmean(valori)
            stddev[key] = statistics.stdev(valori)

            # Print summary: block size, test, mean time, std deviation, fail percentage
            print(f"size: {key[0]}\t test: {key[1]} mean: {mean[key]:.6f} stddev: {stddev[key]:.6f} fails: {((fail_counter.get(key, 0)/len(valori))*100):.2f}%")

if __name__ == "__main__":
    """
    Usage:
        - To parse the latest raw results file in the directory:
        python3 pythony.py
        - To parse a specific raw results file:
        python3 pythony.py --raw-file path/to/test_<test>_results_<jobid>.raw

        It can be also use via make target: see testing/Makefile for details.
    """

    parser = argparse.ArgumentParser(description="Parse CUDA benchmark raw results.")
    parser.add_argument(
        "--raw-file",
        help="Path to a specific raw file (test_<test>_results_<jobid>.raw). If omitted, parse latest.",
    )
    args = parser.parse_args()
    csv_builder(args.raw_file)