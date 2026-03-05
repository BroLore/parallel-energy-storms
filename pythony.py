import csv
import statistics

data = {}
expected = {
    '1' : [(14, 19098.357422), (14, 24859.306641), (10, 30043.429688), (3, 54815.644531)],
    '2' : [(17197, 1654.755371), (17223, 3274.642578), (17229, 5727.363281), (17222, 8155.511230), (15849, 11403.597656), (15924, 14647.188477)],
    '3' : [(10, 12966.631836)],
    '4' : [(16, 12966.632812)],
    '5' : [(9, 12829.288086)],
    '6' : [(16, 12829.288086)],
    '7' : [(507805, 12177.071289), (400548, 23157.615234), (511786, 34230.769531), (511786, 44824.339844)],
    '8' : [(10, 0.000080), (658423, 0.000081), (658423, 0.000078)],
    '9_size_16' : [(5, 189.004868)],
    '9_size_17' : [(15, 193.299606)]
}
def csv_builder():
    fail_counter = {}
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
            elif tokens[0] == 'Result:':
                res = []
                for i in range(1, len(tokens), 2):
                    res.append((int(tokens[i]), float(tokens[i+1])))
                    for i, r  in enumerate(res):
                        if r[0] == expected[test][i][0] and abs(r[1] - expected[test][i][1]) <= 0.0001: continue
                        else: fail_counter[(block_size, test)] = fail_counter.get((block_size, test), 0) + 1 
    
    return fail_counter


fail_counter = csv_builder()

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

        print(f"size: {key[0]}\t test: {key[1]} mean: {mean[key]:.6f} stddev: {stddev[key]:.6f} fails: {fail_counter.get(key, 0)/len(valori)*100:.2f}%")
        