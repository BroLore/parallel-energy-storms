import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns
import sys
import os

# Helper function to prevent overwriting existing plots
def get_unique_filename(directory, filename):
    base, ext = os.path.splitext(filename)
    counter = 1
    new_filename = filename
    while os.path.exists(os.path.join(directory, new_filename)):
        new_filename = f"{base}_{counter}{ext}"
        counter += 1
    return os.path.join(directory, new_filename)


def generate_plots(csv_file, output_dir):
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

    # --- FILTER FOR BLOCK SIZE 128 ---
    df = df[df['block_size'] == 128]
    
    # Check if the dataframe is empty after filtering to avoid errors
    if df.empty:
        print("No data found for block_size == 128. Exiting plot generation.")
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
    
    plt.title('Execution Time Scaling Heatmap (Block Size = 128)', fontsize=16, fontweight='bold')
    
    # X and Y labels already bolded
    plt.xlabel('Layer Size', fontsize=12, fontweight='bold')
    plt.ylabel('Number of Particles', fontsize=12, fontweight='bold')
    
    plt.tight_layout()
    
    # Get a unique filename and save
    heatmap_path = get_unique_filename(output_dir, 'cuda_scaling_heatmap.png')
    plt.savefig(heatmap_path, dpi=300)
    plt.close()
    print(f" -> Saved to {heatmap_path}")

# Example of how to call it:
generate_plots('testing/cuda-testing/custom_test_all_cuda.csv', 'output_plots')

