def csv_builder(raw_results_file, csv_output_file):
    with open(raw_results_file, 'r') as f, open(csv_output_file, 'w') as csv_file:
        lines = f.readlines()
        csv_file.write("test_num,layer_size,num_particles,block_size,time,result\n")  # Header CSV
        
        test_num = None
        layer_size = None
        num_particles = None
        block_size = None
        time = None
        result = None

        for line in lines:
            if line.startswith('H'):
                parts = line.split()
                test_num = parts[1] 
                layer_size = parts[2]
                num_particles = parts[3]
                block_size = parts[4]

            elif line.startswith('T'):
                parts = line.split()
                time = parts[1]
            elif line.startswith('Result:'):
                result = line[8:].strip()  # Rimuove "Result: " e spazi bianchi
                csv_file.write(f"{test_num},{layer_size},{num_particles},{block_size},{time},{result}\n")

def raw_file_parser(raw_results_file):
    dic = dict()
    with open(raw_results_file, 'r') as f:
        for line in f:
            if line.startswith('H'):
                parts = line.split()
                dic['block_size'] = int(parts[1])
                dic['test_num'] = parts[2]
            elif line.startswith('T'):
                parts = line.split()
                dic['time'] = float(parts[1])
            elif line.startswith('Result:'):
                parts = line.split()
                dic['pos'] = int(parts[1])
                dic['energy'] = float(parts[2])

csv_builder('csv_results/custom_test_results.raw', 'csv_results/custom_test_results_table.csv')