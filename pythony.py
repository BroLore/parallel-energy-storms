import csv
import statistics

data = {}
def csv_builder():
    
    with open('out.txt', 'r') as raw, open('tabellozza.csv', 'w') as csv:
        block_size, test = None, None
        csv.write("Block_Size,Test,Time\n")
        for row in raw.readlines():
            tokens = row.split()
            if not tokens: continue
            if tokens[0] == 'H':
                block_size = tokens[1]
                test       = tokens[2]
            elif tokens[0] == 'T':
                tempo = tokens[1]
                csv.write(f"{block_size},{test},{tempo}\n")
    return


csv_builder()
with open('tabellozza.csv', newline='') as csvfile:
    reader = csv.DictReader(csvfile)
    for row in reader:
        key = (row["Block_Size"], row["Test"])
        if key not in data.keys():
            data[key] = []
        data[key].append(float(row["Time"]))
    mean = {}
    stddev = {}
    for key, valori in data.items():
        mean[key] = statistics.fmean(valori)
        stddev[key] = statistics.stdev(valori)

        print(f"size: {key[0]}\t test: {key[1]} mean: {mean[key]:.6f} stddev: {stddev[key]:.6f}")
        