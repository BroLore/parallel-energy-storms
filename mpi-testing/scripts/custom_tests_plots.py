import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns
import sys
import os

def get_unique_filename(directory, base_filename):
    """
    Checks if a file exists in the directory. If it does, appends a number
    to the filename (e.g., chart_1.png, chart_2.png) until it finds a free name.
    """
    name, ext = os.path.splitext(base_filename)
    counter = 1
    current_filename = base_filename
    
    # Keep looping until we find a filename that doesn't exist yet
    while os.path.exists(os.path.join(directory, current_filename)):
        current_filename = f"{name}_{counter}{ext}"
        counter += 1
        
    return os.path.join(directory, current_filename)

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
    df['test_num'] = df['test_num'].astype(int)

    # --- Bar Chart: Average Time per Test ---
    print("Generating Bar Chart...")
    avg_time_df = df.groupby('test_num')['time'].mean().reset_index()
    avg_time_df = avg_time_df.sort_values('test_num')

    plt.figure(figsize=(18, 6))
    sns.barplot(data=avg_time_df, x='test_num', y='time', color='steelblue')
    
    plt.title('Average Execution Time per Test', fontsize=16, fontweight='bold')
    plt.xlabel('Test Number', fontsize=12)
    plt.ylabel('Average Time (seconds)', fontsize=12)
    plt.xticks(rotation=90, fontsize=8) 
    plt.tight_layout()
    
    # Get a unique filename and save
    bar_chart_path = get_unique_filename(output_dir, 'time_per_test_bar.png')
    plt.savefig(bar_chart_path, dpi=300)
    plt.close()
    print(f" -> Saved to {bar_chart_path}")

    # --- Heatmap: Layer Size vs. Particles ---
    print("Generating Heatmap...")
    heatmap_data = df.groupby(['num_particles', 'layer_size'])['time'].mean().reset_index()
    
    pivot_table = heatmap_data.pivot(index='num_particles', columns='layer_size', values='time')
    pivot_table = pivot_table.sort_index(ascending=False)

    plt.figure(figsize=(12, 10))
    sns.heatmap(pivot_table, annot=True, fmt=".2f", cmap='magma', 
                cbar_kws={'label': 'Average Time (seconds)'})
    
    plt.title('Execution Time Scaling Heatmap', fontsize=16, fontweight='bold')
    plt.xlabel('Layer Size', fontsize=12)
    plt.ylabel('Number of Particles', fontsize=12)
    plt.tight_layout()
    
    # Get a unique filename and save
    heatmap_path = get_unique_filename(output_dir, 'scaling_heatmap.png')
    plt.savefig(heatmap_path, dpi=300)
    plt.close()
    print(f" -> Saved to {heatmap_path}")

if __name__ == '__main__':
    if len(sys.argv) != 3:
        print("Usage: python3 plot_results.py <path_to_csv> <output_directory>")
        sys.exit(1)

    csv_file = sys.argv[1]
    output_dir = sys.argv[2]
    os.makedirs(output_dir, exist_ok=True)
    generate_plots(csv_file, output_dir)