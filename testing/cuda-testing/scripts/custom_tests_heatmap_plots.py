"""
Heatmap of CUDA execution time over the custom test suite
(layer size x number of particles) for one block size.

Both axes double at each step, so times span about three orders of magnitude.
The color scale is logarithmic to match: on a linear scale almost every cell
would sit at the dark end and only the top-right corner would show contrast.
"""
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LogNorm
from matplotlib.ticker import FuncFormatter, LogLocator
import seaborn as sns
import sys
import os


# Cells at or above this point of the color scale (0 = darkest, 1 = brightest)
# get black numbers, darker cells white. 0.74 is where magma turns orange.
BLACK_TEXT_FROM = 0.74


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
    
    # Logarithmic color scale over the full range of measured times
    norm = LogNorm(vmin=pivot_table.min().min(), vmax=pivot_table.max().max())
    cmap = plt.get_cmap('magma')
    ax = sns.heatmap(pivot_table, annot=True, fmt=".4f", cmap=cmap, norm=norm)

    # Seaborn only switches to dark text on very light cells, which leaves
    # white numbers on the pink/orange cells. Use our own cut-off instead.
    for text in ax.texts:
        x, y = text.get_position()
        value = pivot_table.iloc[int(y), int(x)]
        text.set_color('black' if norm(value) >= BLACK_TEXT_FROM else 'white')

    # Colorbar: one labelled tick per decade, written as plain seconds
    cbar = ax.collections[0].colorbar
    cbar.ax.yaxis.set_major_locator(LogLocator(base=10))
    cbar.ax.yaxis.set_major_formatter(FuncFormatter(lambda v, _: f"{v:g}"))
    cbar.set_label('Average Time (seconds, log scale)', fontweight='bold')
    
    plt.title(f'Execution Time Scaling Heatmap (Block Size = {block_size})', fontsize=16, fontweight='bold')
    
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
