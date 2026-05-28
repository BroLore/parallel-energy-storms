import csv
import sys

def process_log_to_csv(input_file, output_file):
    # Open the input text file and the output CSV file
    with open(input_file, 'r') as infile, open(output_file, 'w', newline='') as outfile:
        writer = csv.writer(outfile)
        
        # Write the CSV header
        writer.writerow(['test_num', 'time', 'result'])
        
        current_test = None
        current_time = None
        
        # Read the file line by line
        for line in infile:
            line = line.strip()
            
            # - Find the Test Number
            if line.startswith("TEST "):
                current_test = line.split()[1]
                
            # - Find the Time
            elif line.startswith("Time: "):
                current_time = line.split()[1]
                
            # - Find the Result and write the row to the CSV
            elif line.startswith("Result: "):
                # Grab everything after "Result: "
                current_result = line[len("Result: "):].strip()
                
                # Save data to the CSV
                if current_test and current_time and current_result:
                    writer.writerow([current_test, current_time, current_result])
                    current_time = None
                    current_result = None

    print(f"Success! Parsed results saved to {output_file}")

# --- Execution ---
if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: python3 parse_results.py <input.out> <output.csv>")
        sys.exit(1)
        
    input_filename = sys.argv[1]
    output_filename = sys.argv[2]
    
    try:
        process_log_to_csv(input_filename, output_filename)
    except FileNotFoundError:
        print(f"Error: Could not find the file '{input_filename}'. Please check the path.")