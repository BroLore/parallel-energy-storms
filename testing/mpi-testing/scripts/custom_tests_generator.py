"""
Custom test file generator for benchmark runs.

This script creates 100 test folders under `../../test_files/test_files_custom`.
Each folder contains 4 wave files with random `(position, energy)` pairs.
"""

import random
import os

BASE_DIR = os.path.dirname(os.path.abspath(__file__))

def genera_test_particles(file_path, num_particelle, max_posizione, max_energia):
    """
    Generate one particle file inside `custom_test_files/test_<index>/`.

    File format:
    - First line: number of particles
    - Next lines: `<position> <energy>` for each particle

    Args:
        nome_file: Output file name.
        num_particelle: Number of particle rows to generate for this specific wave.
        max_posizione: Upper bound (exclusive) for position values.
        max_energia: Upper bound (inclusive) for energy values.
        k: Wave index (kept for compatibility with caller naming loop).
        i: Test folder index (0-based).
        layer_size: Current layer size (used for folder naming).
    """
    
    with open(file_path, 'w') as f:
        # First line stores how many particle rows follow.
        f.write(f"{num_particelle}\n")
        
        # Generate (position, energy) pairs.
        # random.choices allows repeated positions (sampling with replacement).
        posizioni = random.choices(range(max_posizione), k=num_particelle)
        for pos in posizioni:
            energia = random.randint(1, max_energia)
            f.write(f"{pos} {energia}\n")
            
    print(f"File '{file_path}' generato con {num_particelle} particelle.")


def generate_custom_tests():
    # Initialize Directory
    fib_dir = os.path.join(BASE_DIR, '..', '..', '..', 'test_files', 'custom_tests')
    os.makedirs(fib_dir, exist_ok=True)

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
            test_dir = os.path.join(fib_dir, f'test_{(i*10)+j+1}_l{layer_size}_p{n_part_test}')
            os.makedirs(test_dir, exist_ok=True)

            for k in range(4):
                n_part_wave = n_part_test // 4  # Use integer division
                file_path = os.path.join(test_dir, f"test_l{layer_size}_p{n_part_wave}_v{k}")
                
                # Passed n_part_wave for generation, and layer_size/n_part_test for folder naming
                genera_test_particles(
                    file_path=file_path,
                    num_particelle=n_part_wave, 
                    max_posizione=layer_size, 
                    max_energia=max_energy
                )

            # Increase particle budget for next folder.
            n_part_test *= 2    

        # Increase layer size for next outer group.
        layer_size *= 2

def generate_fibonacci_tests():
    # Initialize Directory
    fib_dir = os.path.join(BASE_DIR, '..', '..', '..', 'test_files', 'custom_fibonacci_tests')
    os.makedirs(fib_dir, exist_ok=True)

    # Base generation parameters.
    max_energy = 5000             # Maximum generated particle energy.
    initial_layer_size = 2048     # Initial simulation layer size.
    initial_num_part_test = 2048  # Initial total particles per test folder.
    
    # Initialize variables for Fibonacci scaling
    layer_size = initial_layer_size
    prev_layer = initial_layer_size  
    
    # Build 13 groups of tests to reach the ~1.2 million scale.
    for i in range(13):
        
        n_part_test = initial_num_part_test
        prev_part = initial_num_part_test 
        
        # Inside each layer-size group, create 13 test folders.
        for j in range(13):
            test_dir = os.path.join(fib_dir, f'test_{(i*13)+j+1}_l{layer_size}_p{n_part_test}')
            os.makedirs(test_dir, exist_ok=True)
            
            for k in range(4):                                
                n_part_wave = int(n_part_test / 4)
                file_path = os.path.join(test_dir, f"test_l{layer_size}_p{n_part_wave}_v{k}")
                
                genera_test_particles(
                    file_path=file_path, 
                    num_particelle=n_part_wave, 
                    max_posizione=layer_size, 
                    max_energia=max_energy
                )
            
            # --- Fibonacci Particle Scaling ---
            next_part = n_part_test + prev_part
            prev_part = n_part_test
            n_part_test = next_part    

        # --- Fibonacci Layer Scaling ---
        next_layer = layer_size + prev_layer
        prev_layer = layer_size
        layer_size = next_layer

if __name__ == "__main__":
    generate_custom_tests()
    generate_fibonacci_tests()