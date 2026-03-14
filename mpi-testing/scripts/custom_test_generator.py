"""
Custom test file generator for benchmark runs.

This script creates 100 test folders under `testing/custom_test_files/`.
Each folder contains 4 wave files with random `(position, energy)` pairs.
"""

import random
import os

BASE_DIR = os.path.dirname(os.path.abspath(__file__))

def genera_test_particles(nome_file, num_particelle, max_posizione, max_energia, k, i):
    """
    Generate one particle file inside `custom_test_files/test_<index>/`.

    File format:
    - First line: number of particles
    - Next lines: `<position> <energy>` for each particle

    Args:
        nome_file: Output file name.
        num_particelle: Number of particle rows to generate.
        max_posizione: Upper bound (exclusive) for position values.
        max_energia: Upper bound (inclusive) for energy values.
        k: Wave index (kept for compatibility with caller naming loop).
        i: Test folder index (0-based).
    """
    
    # Create destination folder for this generated test if needed.
    directory = os.path.join(BASE_DIR, '../../test_files_custom', f'test_{i+1}_l{layer_size}_p{num_particelle}')
    os.makedirs(directory, exist_ok=True)
    percorso = os.path.join(directory, nome_file)
    
    with open(percorso, 'w') as f:
        # First line stores how many particle rows follow.
        f.write(f"{num_particelle}\n")
        
        # Generate (position, energy) pairs.
        # random.choices allows repeated positions (sampling with replacement).
        posizioni = random.choices(range(max_posizione), k=num_particelle)
        for pos in posizioni:
            energia = random.randint(1, max_energia)
            f.write(f"{pos} {energia}\n")
            
    print(f"File '{percorso}' generato con {num_particelle} particelle.")


if __name__ == "__main__":
    # Base generation parameters.
    max_energy = 5000             # Maximum generated particle energy.
    initial_layer_size = 2048     # Initial simulation layer size.
    initial_num_part_test = 2048  # Initial total particles per test folder.
    
    layer_size = initial_layer_size
    
    # Build 10 groups of tests. After each group, the layer size doubles.
    for i in range(10):
        
        n_part_test = initial_num_part_test
        
        # Inside each layer-size group, create 10 test folders.
        # For each folder:
        # - Create 4 wave files
        # - Each wave gets one quarter of current particle budget
        # - Then double particle budget for next folder
        for j in range(10):
            for k in range(4):
                n_part_wave = int(n_part_test / 4)
                genera_test_particles(f"test_l{layer_size}_p{n_part_wave}_v{k}", n_part_test, layer_size, max_energy, k, (i*10)+j)
            n_part_test *= 2    

        # Increase layer size for next outer group.
        layer_size *= 2