"""
Heatmap of CUDA execution time over the custom test suite
(layer size x number of particles) for one block size.
"""
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import seaborn as sns
import sys
import os

def generate_plots(csv_file, output_dir, block_size=128):
    # --- Load and Clean the Data ---
    try:
        df = pd.read_csv(csv_file)
    except FileNotFoundError:
        print(f"Error: Could not find '{csv_file}'.")
        sys.exit(1)

    # Make sure the output directory exists
    os.makedirs(output_dir, exist_ok=True)

    # Ensure test_num is an integer for proper sorting
    if 'test_num' in df.columns:
        df['test_num'] = df['test_num'].astype(int)

    # --- FILTER ON ONE BLOCK SIZE ---
    df = df[df['block_size'] == block_size]

    # Check if the dataframe is empty after filtering to avoid errors
    if df.empty:
        print(f"No data found for block_size == {block_size}. Exiting plot generation.")
        return

    # --- Heatmap: Layer Size vs. Particles ---
    print("Generating Heatmap...")
    # Calculate the average time for each num_particles/layer_size combination
    heatmap_data = df.groupby(['num_particles', 'layer_size'])['time'].mean().reset_index()
    
    # Pivot the data for the heatmap
    pivot_table = heatmap_data.pivot(index='num_particles', columns='layer_size', values='time')
    pivot_table = pivot_table.sort_index(ascending=False)

    plt.figure(figsize=(12, 10))
    
    # --- CHANGED: Assigned the heatmap to 'ax' so we can modify the colorbar ---
    ax = sns.heatmap(pivot_table, annot=True, fmt=".4f", cmap='magma')
    
    # --- CHANGED: Grabbed the colorbar and set a bold label ---
    cbar = ax.collections[0].colorbar
    cbar.set_label('Average Time (seconds)', fontweight='bold')
    
    plt.title(f'Execution Time Scaling Heatmap (Block Size = {block_size})', fontsize=16, fontweight='bold')
    
    # X and Y labels already bolded
    plt.xlabel('Layer Size', fontsize=12, fontweight='bold')
    plt.ylabel('Number of Particles', fontsize=12, fontweight='bold')
    
    plt.tight_layout()
    
    heatmap_path = os.path.join(output_dir, 'cuda_scaling_heatmap.png')
    plt.savefig(heatmap_path, dpi=300)
    plt.close()
    print(f" -> Saved to {heatmap_path}")

if __name__ == "__main__":
    # Usage: custom_tests_heatmap_plots.py [csv_file] [output_dir] [block_size]
    csv_file = sys.argv[1] if len(sys.argv) > 1 else 'csv_results/custom_tests_output.csv'
    output_dir = sys.argv[2] if len(sys.argv) > 2 else 'plots'
    block_size = int(sys.argv[3]) if len(sys.argv) > 3 else 128
    generate_plots(csv_file, output_dir, block_size)
