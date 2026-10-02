import csv
import sys
import math
import statistics
from collections import defaultdict

expected = {
    '1'  : [(14, 10913.346680), (26, 14270.079102), (10, 17167.673828), (3, 31323.224609)],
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

def parse_result_string(res_str):
    """
    Converts the raw result string from the CSV into a list of tuples.
    Example: '14 10913.34 26 14270.07' -> [(14, 10913.34), (26, 14270.07)]
    """
    parts = res_str.split()
    parsed = []

    for i in range(0, len(parts), 2):
        if i + 1 < len(parts):
            parsed.append((int(parts[i]), float(parts[i+1])))
    return parsed

def check_match(actual_list, expected_list):
    """
    Compares the actual results against the expected results robustly.
    Accounts for minor floating-point differences
    """
    if len(actual_list) != len(expected_list):
        return False
        
    for (act_i, act_f), (exp_i, exp_f) in zip(actual_list, expected_list):
        if act_i != exp_i: 
            return False
        
        if not math.isclose(act_f, exp_f, rel_tol=1e-4, abs_tol=1e-5):
            return False
            
    return True

def generate_report(csv_file, report_file):
    """Reads the CSV, processes the stats, and writes the final text report."""
    
    test_data = defaultdict(lambda: {'times': [], 'passes': 0, 'fails': 0})
    
    # --- Step 1: Read and Analyze the Data ---
    try:
        with open(csv_file, 'r') as f:
            reader = csv.DictReader(f)
            for row in reader:
                t_num = row['test_num']
                time_val = float(row['time'])
                
                test_data[t_num]['times'].append(time_val)
                
                actual_parsed = parse_result_string(row['result'])
                is_pass = check_match(actual_parsed, expected.get(t_num, []))
                
                if is_pass:
                    test_data[t_num]['passes'] += 1
                else:
                    test_data[t_num]['fails'] += 1

    except FileNotFoundError:
        print(f"Error: Could not find '{csv_file}'.")
        sys.exit(1)

    # --- Step 2: Write the Report to the File ---
    try:
        with open(report_file, 'w') as out_f:
            
            # Adjusted width for the wider table
            table_width = 106
            
            out_f.write("\n" + "=" * table_width + "\n")
            out_f.write(f"{'SIMULATION TEST REPORT':^{table_width}}\n")
            out_f.write("=" * table_width + "\n")
            
            # Expanded Header
            out_f.write(f"{'Test':<5} | {'Avg Time (s)':<12} | {'Min Time (s)':<12} | {'Max Time (s)':<12} | {'Std Dev (s)':<11} | {'Runs':<5} | {'Fail %':<7} | {'Status'}\n")
            out_f.write("-" * table_width + "\n")
            
            for t_num in sorted(test_data.keys(), key=lambda x: int(x)):
                data = test_data[t_num]
                times = data['times']
                runs = len(times)
                
                # --- New Statistical Calculations ---
                if runs > 0:
                    avg_time = sum(times) / runs
                    min_time = min(times)
                    max_time = max(times)
                    fails = data['fails']
                    fail_pct = (fails / runs) * 100
                else:
                    avg_time = min_time = max_time = fails = fail_pct = 0
                
                # Standard deviation requires at least 2 data points
                if runs > 1:
                    std_dev = statistics.stdev(times)
                else:
                    std_dev = 0.0
                
                if fail_pct == 0:
                    status = "✅ PERFECT"
                elif fail_pct < 100:
                    status = "⚠️ FLAKY"
                else:
                    status = "❌ FAILING"
                    
                # Write the expanded formatted row
                out_f.write(f" {t_num:<4} | {avg_time:<12.6f} | {min_time:<12.6f} | {max_time:<12.6f} | {std_dev:<11.6f} | {runs:<5} | {fail_pct:>6.1f}% | {status}\n")
            
            out_f.write("=" * table_width + "\n")
            
    except IOError:
        print(f"Error: Could not write to '{report_file}'.")

# --- Execution ---
if __name__ == '__main__':
    if len(sys.argv) != 3:
        print("Usage: python3 generate_report.py <path_to_results.csv> <path_to_report.txt>")
        sys.exit(1)
        
    generate_report(sys.argv[1], sys.argv[2])