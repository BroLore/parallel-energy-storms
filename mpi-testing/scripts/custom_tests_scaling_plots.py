import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns
import os
import numpy as np
import matplotlib.colors as mcolors
import matplotlib.ticker as ticker

# ==========================================
# 0. CONFIGURATION & SETUP
# ==========================================
CSV_FILE_PATH = 'csv_results/custom_tests_output.csv'

# We now define multiple problem sizes to demonstrate Gustafson's Law
PROBLEM_SIZES = {
    'Small (16K)':  {'layer': 16384,   'parts': 16384},
    'Medium (131K)':{'layer': 131072,  'parts': 131072},
    'Large (1M)':   {'layer': 1048576, 'parts': 1048576},
    'Layer-Bound':  {'layer': 1048576, 'parts': 2048},
    'Part-Bound':   {'layer': 2048,    'parts': 1048576}
}

# Used for the primary table and weak scaling
PRIMARY_LAYER_SIZE = 1048576
PRIMARY_NUM_PARTICLES = 1048576

OUTPUT_DIR = 'plots'
os.makedirs(OUTPUT_DIR, exist_ok=True)

CORE_TICKS = [1, 2, 4, 8, 16, 32, 64, 128]

sns.set_theme(style="white", context="paper")

def format_hpc_plot(ax, title, xlabel, ylabel, x_ticks=None, log_x=True, log_y=False):
    """Helper function to keep plotting code DRY and consistent."""
    ax.grid(True, linestyle=':', alpha=0.5, color='gray')
    ax.set_axisbelow(True) 
    ax.tick_params(bottom=True, left=True, color='black', labelsize=11)
    # left=False ensures the y-axis line stays visible
    sns.despine(ax=ax, top=True, right=True, left=False)
    ax.set_title(title, fontsize=14, fontweight='bold', pad=15)
    ax.set_xlabel(xlabel, fontsize=12, fontweight='bold')
    ax.set_ylabel(ylabel, fontsize=12, fontweight='bold')
    
    if log_x and x_ticks is not None:
        ax.set_xscale('log', base=2)
        ax.set_xticks(x_ticks)
        ax.set_xticklabels([str(t) for t in x_ticks])
        # Ensure the plot visually starts before the first tick and ends after the last
        # This allows the background shading to bleed cleanly to the edges!
        ax.set_xlim(min(x_ticks) * 0.8, max(x_ticks) * 1.25)
        
    if log_y:
        ax.set_yscale('log', base=10)

def fmt_sz(sz):
    """Helper to format large numbers cleanly (e.g., 16384 -> 16k)"""
    return f"{sz//1048576}M" if sz >= 1048576 else f"{sz//1024}k"

# ==========================================
# 1. LOAD AND CLEAN DATA
# ==========================================
try:
    df = pd.read_csv(CSV_FILE_PATH)
except FileNotFoundError:
    print(f"Error: Could not find the file at {CSV_FILE_PATH}")
    print("Please ensure the script is running from the correct directory.")
    exit()

df = df.dropna(subset=['time'])
df = df.sort_values(by='total_cores')
max_cores = df['total_cores'].max()
min_cores_global = df['total_cores'].min()

# ==========================================
# 2. STRONG SCALING (MULTI-SIZE)
# ==========================================
strong_dfs = {}
for name, params in PROBLEM_SIZES.items():
    sdf = df[(df['layer_size'] == params['layer']) & (df['num_particles'] == params['parts'])].copy()
    if not sdf.empty:
        min_c = sdf['total_cores'].min()
        t_base = sdf[sdf['total_cores'] == min_c]['time'].mean()
        sdf['speedup'] = (t_base / sdf['time']) * min_c
        sdf['efficiency'] = sdf['speedup'] / sdf['total_cores']
        
        # Calculate Karp-Flatt Metric
        # p represents the number of parallel units relative to the baseline
        p = sdf['total_cores'] / min_c
        # Karp-Flatt is undefined for p=1 (division by zero), so we use np.where to assign NaN for the baseline
        sdf['karp_flatt'] = np.where(p > 1, ((1.0 / sdf['speedup']) - (1.0 / p)) / (1.0 - (1.0 / p)), np.nan)
        
        strong_dfs[name] = sdf

if 'Large (1M)' in strong_dfs:
    print("\n--- STRONG SCALING TABLE (Large 1M Size) ---")
    summary_df = strong_dfs['Large (1M)'].groupby('total_cores', as_index=False)[['time', 'speedup', 'efficiency', 'karp_flatt']].mean()
    print(summary_df.sort_values(by='total_cores', ascending=False).to_string(index=False))

# ==========================================
# 3. WEAK SCALING
# ==========================================
weak_targets = {1: 8192, 4: 32768, 8: 65536, 16: 131072, 32: 262144, 64: 524288, 128: 1048576}
weak_dfs_list = []

for cores, parts in weak_targets.items():
    mask = (df['total_cores'] == cores) & (df['num_particles'] == parts) & (df['layer_size'] == PRIMARY_LAYER_SIZE)
    weak_dfs_list.append(df[mask])

weak_df = pd.concat(weak_dfs_list, ignore_index=True)

if not weak_df.empty:
    min_cores_weak = weak_df['total_cores'].min()
    t_base_weak = weak_df[weak_df['total_cores'] == min_cores_weak]['time'].mean()
    weak_df['efficiency'] = t_base_weak / weak_df['time']
    weak_df['speedup'] = weak_df['total_cores'] * weak_df['efficiency']
    
    print("\n--- WEAK SCALING TABLE ---")
    summary_weak = weak_df.groupby(['total_cores', 'num_particles'], as_index=False)[['time', 'speedup', 'efficiency']].mean()
    print(summary_weak.sort_values(by='total_cores', ascending=False).to_string(index=False))

# ==========================================
# 4. PLOTTING THE GRAPHS
# ==========================================
# Slick "Viridis" inspired palette for cohesion with the heatmap
colors = {
    'Small (16K)': '#5ec962',    # Viridis Light Green
    'Medium (131K)': '#21918c',  # Viridis Teal
    'Large (1M)': '#440154',     # Viridis Dark Purple
    'Layer-Bound': '#fca50a',    # Warm Orange contrast
    'Part-Bound': '#c51b8a'      # Deep Magenta contrast
}
markers = {
    'Small (16K)': '^', 
    'Medium (131K)': 's', 
    'Large (1M)': 'o',
    'Layer-Bound': 'v',
    'Part-Bound': 'D'
}

# Graph 1: Strong Scaling (Speedup)
if strong_dfs:
    fig1, ax1 = plt.subplots(1, 1, figsize=(8, 5))
    
    # Expanded boundaries to bleed off the edges (0.1 to 1000)
    ax1.axvspan(0.1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax1.axvspan(32, 1000, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax1.axvline(16, color='#21918c', linestyle=':', alpha=0.6, label='Socket Boundary (16)')
    ax1.axvline(32, color='#440154', linestyle='--', alpha=0.6, label='Node Boundary (32)')
    
    for name, sdf in strong_dfs.items():
        layer_sz = PROBLEM_SIZES[name]['layer']
        parts_num = PROBLEM_SIZES[name]['parts']
        label_text = f"{name.split(' ')[0]} (Layer {fmt_sz(layer_sz)}, parts: {fmt_sz(parts_num)})"
        sns.lineplot(data=sdf, x='total_cores', y='speedup', ax=ax1, marker=markers[name], color=colors[name], errorbar='sd', label=label_text, linewidth=2, markersize=7)
    
    # Ideal line based on the full array of cores (smooth curve)
    ideal_cores = np.linspace(min_cores_global, max_cores, 100)
    ax1.plot(ideal_cores, ideal_cores, linestyle='--', color='gray', label='Ideal Speedup')
    
    format_hpc_plot(ax1, 'Strong Scaling: Speedup Across Problem Sizes', 'Number of Cores', 'Speedup Factor', CORE_TICKS)
    ax1.legend(loc='upper left', frameon=True, prop={'weight': 'bold', 'size': 9})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '01_strong_scaling_speedup.png'), dpi=300)
    plt.close()

# Graph 2: Weak Scaling (Time)
if not weak_df.empty:
    fig2, ax2 = plt.subplots(1, 1, figsize=(8, 5))
    
    # Expanded boundaries to bleed off the edges (0.1 to 1000)
    ax2.axvspan(0.1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax2.axvspan(32, 1000, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax2.axvline(16, color='#21918c', linestyle=':', alpha=0.6, label='Socket Boundary (16)')
    ax2.axvline(32, color='#440154', linestyle='--', alpha=0.6, label='Node Boundary (32)')
    
    # Using the Viridis Teal for the weak scaling line
    sns.lineplot(data=weak_df, x='total_cores', y='time', ax=ax2, marker='o', color='#21918c', errorbar='sd', label='Actual Time', linewidth=2, markersize=7)
    ax2.axhline(y=t_base_weak, color='gray', linestyle='--', label='Ideal Time')
    
    format_hpc_plot(ax2, 'Weak Scaling: Execution Time vs. Core Count', 'Number of Cores', 'Time (Seconds)', CORE_TICKS)
    
    summary_weak = weak_df.groupby('total_cores')['time'].mean()
    for x, y in zip(summary_weak.index, summary_weak.values):
        ax2.annotate(f'{y:.3f}s', (x, y), textcoords="offset points", xytext=(0,8), ha='center', fontsize=9, fontweight='bold')
    
    ax2.set_ylim(bottom=max(0, min(weak_df['time']) * 0.8))
    ax2.legend(loc='lower left', frameon=True, prop={'weight': 'bold', 'size': 9})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '02_weak_scaling_execution_time.png'), dpi=300)
    plt.close()

# Graph 3: Strong Scaling Efficiency
if strong_dfs:
    fig3, ax3 = plt.subplots(1, 1, figsize=(8, 5))
    
    # Expanded boundaries to bleed off the edges (0.1 to 1000)
    ax3.axvspan(0.1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax3.axvspan(32, 1000, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax3.axvline(16, color='#21918c', linestyle=':', alpha=0.6)
    ax3.axvline(32, color='#440154', linestyle='--', alpha=0.6)
    
    for name, sdf in strong_dfs.items():
        layer_sz = PROBLEM_SIZES[name]['layer']
        parts_num = PROBLEM_SIZES[name]['parts']
        label_text = f"{name.split(' ')[0]} (Layer {fmt_sz(layer_sz)}, parts: {fmt_sz(parts_num)})"
        sns.lineplot(data=sdf, x='total_cores', y='efficiency', ax=ax3, marker=markers[name], color=colors[name], errorbar='sd', label=label_text, linewidth=2, markersize=7)
        
    ax3.axhline(y=1.0, color='gray', linestyle='--', label='Ideal Efficiency (1.0)')
    format_hpc_plot(ax3, 'Strong Scaling: Efficiency Across Problem Sizes', 'Number of Cores', 'Efficiency', CORE_TICKS)
    ax3.legend(loc='lower left', frameon=True, prop={'weight': 'bold', 'size': 9})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '03_strong_scaling_efficiency.png'), dpi=300)
    plt.close()

# Graph 4: Weak Scaling Efficiency
if not weak_df.empty:
    fig4, ax4 = plt.subplots(1, 1, figsize=(8, 5))
    
    # Expanded boundaries to bleed off the edges (0.1 to 1000)
    ax4.axvspan(0.1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax4.axvspan(32, 1000, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax4.axvline(16, color='#21918c', linestyle=':', alpha=0.6)
    ax4.axvline(32, color='#440154', linestyle='--', alpha=0.6)
    
    sns.lineplot(data=weak_df, x='total_cores', y='efficiency', ax=ax4, marker='o', color='#21918c', errorbar='sd', label='Weak Scaling Efficiency', linewidth=2, markersize=7)
    ax4.axhline(y=1.0, color='gray', linestyle='--', label='Ideal Efficiency (1.0)')
    
    format_hpc_plot(ax4, 'Weak Scaling: Efficiency vs. Core Count', 'Number of Cores', 'Efficiency', CORE_TICKS)
    ax4.legend(loc='lower left', frameon=True, prop={'weight': 'bold', 'size': 9})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '04_weak_scaling_efficiency.png'), dpi=300)
    plt.close()

# Graph 5: Parameter Space Speedup Heatmap (Max Cores vs Min Cores)
min_cores_df = df[df['total_cores'] == min_cores_global].copy()
max_cores_df = df[df['total_cores'] == max_cores].copy()
if not max_cores_df.empty and not min_cores_df.empty:
    fig5, ax5 = plt.subplots(1, 1, figsize=(9, 7))
    
    # Merge max cores and min cores data to calculate speedup for every combination
    merged_df = pd.merge(min_cores_df, max_cores_df, on=['layer_size', 'num_particles'], suffixes=('_min', '_max'))
    merged_df['speedup'] = merged_df['time_min'] / merged_df['time_max']
    
    # We use a standard linear mapping here since speedup scales linearly, not exponentially
    speedup_pivot = merged_df.pivot_table(index='layer_size', columns='num_particles', values='speedup', aggfunc='mean')
    
    # Speedup values are large enough that 1 decimal place (.1f) is perfectly readable
    sns.heatmap(speedup_pivot, cmap="magma", annot=True, fmt=".1f", annot_kws={"size": 9}, ax=ax5, square=True)
    
    # Extract the colorbar and set the label to be bold
    cbar5 = ax5.collections[0].colorbar
    cbar5.set_label(f'Speedup Factor ({max_cores} Cores vs {min_cores_global} Core)', fontweight='bold', fontsize=12)
    
    # Updated title to use the "128 / 1 cores" format dynamically
    ax5.set_title(f'Speedup Heatmap: Layer Size vs. Particles ({max_cores} / {min_cores_global} cores)', fontsize=14, fontweight='bold', pad=15)
    ax5.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax5.set_ylabel('Layer Size', fontsize=12, fontweight='bold')
    
    ax5.set_xticklabels([fmt_sz(int(float(x.get_text()))) for x in ax5.get_xticklabels()])
    ax5.set_yticklabels([fmt_sz(int(float(y.get_text()))) for y in ax5.get_yticklabels()])
    
    # Invert Y axis so small layers are at the bottom
    ax5.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '05_speedup_heatmap.png'), dpi=300)
    plt.close()

# Define NODE_CORES for Graph 6 and Graph 7
NODE_CORES = 32
node_cores_df = df[df['total_cores'] == NODE_CORES].copy()

# Graph 6: Parameter Space Multi-Node Speedup Heatmap (Max Cores vs 32 Cores)
if not max_cores_df.empty and not node_cores_df.empty and max_cores > NODE_CORES:
    fig6, ax6 = plt.subplots(1, 1, figsize=(9, 7))
    
    # Merge max cores and 1-node cores data to calculate speedup across the network
    merged_node_df = pd.merge(node_cores_df, max_cores_df, on=['layer_size', 'num_particles'], suffixes=('_node', '_max'))
    merged_node_df['speedup'] = merged_node_df['time_node'] / merged_node_df['time_max']
    
    speedup_node_pivot = merged_node_df.pivot_table(index='layer_size', columns='num_particles', values='speedup', aggfunc='mean')
    
    sns.heatmap(speedup_node_pivot, cmap="magma", annot=True, fmt=".1f", annot_kws={"size": 9}, ax=ax6, square=True)
    
    # Extract the colorbar and set the label to be bold
    cbar6 = ax6.collections[0].colorbar
    cbar6.set_label(f'Speedup Factor ({max_cores} Cores vs {NODE_CORES} Cores)', fontweight='bold', fontsize=12)
    
    # Title showing multi-node comparison
    ax6.set_title(f'Inter-Node Speedup Heatmap: Layer Size vs. Particles ({max_cores} / {NODE_CORES} cores)', fontsize=14, fontweight='bold', pad=15)
    ax6.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax6.set_ylabel('Layer Size', fontsize=12, fontweight='bold')
    
    ax6.set_xticklabels([fmt_sz(int(float(x.get_text()))) for x in ax6.get_xticklabels()])
    ax6.set_yticklabels([fmt_sz(int(float(y.get_text()))) for y in ax6.get_yticklabels()])
    
    # Invert Y axis so small layers are at the bottom
    ax6.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '06_inter_node_speedup_heatmap.png'), dpi=300)
    plt.close()

# Graph 7: Parameter Space Intra-Node Speedup Heatmap (32 Cores vs Min Cores)
if not node_cores_df.empty and not min_cores_df.empty and NODE_CORES > min_cores_global:
    fig7, ax7 = plt.subplots(1, 1, figsize=(9, 7))
    
    # Merge 1-node cores and min cores data to calculate intra-node speedup
    merged_intra_df = pd.merge(min_cores_df, node_cores_df, on=['layer_size', 'num_particles'], suffixes=('_min', '_node'))
    merged_intra_df['speedup'] = merged_intra_df['time_min'] / merged_intra_df['time_node']
    
    speedup_intra_pivot = merged_intra_df.pivot_table(index='layer_size', columns='num_particles', values='speedup', aggfunc='mean')
    
    sns.heatmap(speedup_intra_pivot, cmap="magma", annot=True, fmt=".1f", annot_kws={"size": 9}, ax=ax7, square=True)
    
    # Extract the colorbar and set the label to be bold
    cbar7 = ax7.collections[0].colorbar
    cbar7.set_label(f'Speedup Factor ({NODE_CORES} Cores vs {min_cores_global} Core)', fontweight='bold', fontsize=12)
    
    # Title showing intra-node comparison
    ax7.set_title(f'Intra-Node Speedup Heatmap: Layer Size vs. Particles ({NODE_CORES} / {min_cores_global} cores)', fontsize=14, fontweight='bold', pad=15)
    ax7.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax7.set_ylabel('Layer Size', fontsize=12, fontweight='bold')
    
    ax7.set_xticklabels([fmt_sz(int(float(x.get_text()))) for x in ax7.get_xticklabels()])
    ax7.set_yticklabels([fmt_sz(int(float(y.get_text()))) for y in ax7.get_yticklabels()])
    
    # Invert Y axis so small layers are at the bottom
    ax7.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '07_intra_node_speedup_heatmap.png'), dpi=300)
    plt.close()

# Graph 8: Karp-Flatt Metric
if strong_dfs:
    fig8, ax8 = plt.subplots(1, 1, figsize=(8, 5))
    
    # Expanded boundaries to bleed off the edges (0.1 to 1000)
    ax8.axvspan(0.1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax8.axvspan(32, 1000, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax8.axvline(16, color='#21918c', linestyle=':', alpha=0.6)
    ax8.axvline(32, color='#440154', linestyle='--', alpha=0.6)
    
    for name, sdf in strong_dfs.items():
        layer_sz = PROBLEM_SIZES[name]['layer']
        parts_num = PROBLEM_SIZES[name]['parts']
        label_text = f"{name.split(' ')[0]} (Layer {fmt_sz(layer_sz)}, parts: {fmt_sz(parts_num)})"
        
        # Filter out cases where total_cores == min_cores (Karp-Flatt undefined for p=1)
        kf_data = sdf.dropna(subset=['karp_flatt'])
        if not kf_data.empty:
            sns.lineplot(data=kf_data, x='total_cores', y='karp_flatt', ax=ax8, marker=markers[name], color=colors[name], errorbar='sd', label=label_text, linewidth=2, markersize=7)
        
    format_hpc_plot(ax8, 'Karp-Flatt Metric: Serial Fraction vs. Core Count', 'Number of Cores', 'Karp-Flatt Metric (e)', CORE_TICKS)
    
    # Karp-Flatt tends to be very small, so sometimes standard linear works better, but log_x is true
    ax8.legend(loc='upper left', frameon=True, prop={'weight': 'bold', 'size': 9})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '08_karp_flatt_metric.png'), dpi=300)
    plt.close()

print("\nGraphs have been successfully generated and saved in the 'plots' directory:")
print("1. 01_strong_scaling_speedup.png (Shows Variance Bands & Smooth Ideal Curve)")
print("2. 02_weak_scaling_execution_time.png (Shows Variance Bands)")
print("3. 03_strong_scaling_efficiency.png (Shows Variance Bands)")
print("4. 04_weak_scaling_efficiency.png (NEW: Weak Scaling Efficiency with Variance)")
print("5. 05_speedup_heatmap.png (Overall Speedup: Max / Min)")
print("6. 06_inter_node_speedup_heatmap.png (Inter-Node Speedup: Max / 32)")
print("7. 07_intra_node_speedup_heatmap.png (Intra-Node Speedup: 32 / Min)")
print("8. 08_karp_flatt_metric.png")