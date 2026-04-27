import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns
import os
import numpy as np
import matplotlib.colors as mcolors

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
        sdf = sdf.groupby(['total_cores'], as_index=False)['time'].mean()
        min_c = sdf['total_cores'].min()
        t_base = sdf[sdf['total_cores'] == min_c]['time'].values[0]
        sdf['speedup'] = (t_base / sdf['time']) * min_c
        sdf['efficiency'] = sdf['speedup'] / sdf['total_cores']
        strong_dfs[name] = sdf

if 'Large (1M)' in strong_dfs:
    print("\n--- STRONG SCALING TABLE (Large 1M Size) ---")
    print(strong_dfs['Large (1M)'].sort_values(by='total_cores', ascending=False)[['total_cores', 'time', 'speedup', 'efficiency']].to_string(index=False))

# ==========================================
# 3. WEAK SCALING
# ==========================================
weak_targets = {1: 8192, 4: 32768, 8: 65536, 16: 131072, 32: 262144, 64: 524288, 128: 1048576}
weak_rows = []

for cores, parts in weak_targets.items():
    row = df[(df['total_cores'] == cores) & (df['num_particles'] == parts) & (df['layer_size'] == PRIMARY_LAYER_SIZE)]
    if not row.empty:
        weak_rows.append({'total_cores': cores, 'num_particles': parts, 'time': row['time'].mean()})

weak_df = pd.DataFrame(weak_rows)

if not weak_df.empty:
    min_cores_weak = weak_df['total_cores'].min()
    t_base_weak = weak_df[weak_df['total_cores'] == min_cores_weak]['time'].values[0]
    weak_df['efficiency'] = t_base_weak / weak_df['time']
    weak_df['speedup'] = weak_df['total_cores'] * weak_df['efficiency']
    
    print("\n--- WEAK SCALING TABLE ---")
    print(weak_df.sort_values(by='total_cores', ascending=False)[['total_cores', 'num_particles', 'time', 'speedup', 'efficiency']].to_string(index=False))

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
    
    # Slick, subtle hardware boundaries
    ax1.axvspan(1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax1.axvspan(32, 128, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax1.axvline(16, color='#21918c', linestyle=':', alpha=0.6, label='Socket Boundary (16)')
    ax1.axvline(32, color='#440154', linestyle='--', alpha=0.6, label='Node Boundary (32)')
    
    for name, sdf in strong_dfs.items():
        layer_sz = PROBLEM_SIZES[name]['layer']
        parts_num = PROBLEM_SIZES[name]['parts']
        label_text = f"{name.split(' ')[0]} (Layer {fmt_sz(layer_sz)}, parts: {fmt_sz(parts_num)})"
        ax1.plot(sdf['total_cores'], sdf['speedup'], marker=markers[name], color=colors[name], linewidth=2, markersize=7, label=label_text)
    
    # Ideal line based on the full array of cores to properly render the curve on a semi-log plot
    ax1.plot(CORE_TICKS, CORE_TICKS, linestyle='--', color='gray', label='Ideal Speedup')
    
    format_hpc_plot(ax1, 'Strong Scaling: Speedup Across Problem Sizes', 'Number of Cores', 'Speedup Factor', CORE_TICKS)
    ax1.legend(loc='upper left', frameon=True, prop={'weight': 'bold', 'size': 9})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '01_strong_scaling_speedup.png'), dpi=300)
    plt.close()

# Graph 2: Weak Scaling (Time)
if not weak_df.empty:
    fig2, ax2 = plt.subplots(1, 1, figsize=(8, 5))
    
    # Slick, subtle hardware boundaries
    ax2.axvspan(1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax2.axvspan(32, 128, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax2.axvline(16, color='#21918c', linestyle=':', alpha=0.6, label='Socket Boundary (16)')
    ax2.axvline(32, color='#440154', linestyle='--', alpha=0.6, label='Node Boundary (32)')
    
    # Using the Viridis Teal for the weak scaling line
    ax2.plot(weak_df['total_cores'], weak_df['time'], marker='o', color='#21918c', linewidth=2, markersize=7, label='Actual Time')
    ax2.axhline(y=t_base_weak, color='gray', linestyle='--', label='Ideal Time')
    
    format_hpc_plot(ax2, 'Weak Scaling: Execution Time vs. Core Count', 'Number of Cores', 'Time (Seconds)', CORE_TICKS)
    for x, y in zip(weak_df['total_cores'], weak_df['time']):
        ax2.annotate(f'{y:.3f}s', (x, y), textcoords="offset points", xytext=(0,8), ha='center', fontsize=9, fontweight='bold')
    
    ax2.set_ylim(bottom=max(0, min(weak_df['time']) * 0.8))
    ax2.legend(loc='lower left', frameon=True, prop={'weight': 'bold', 'size': 9})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '02_weak_scaling_execution_time.png'), dpi=300)
    plt.close()

# Graph 3: Strong Scaling Efficiency
if strong_dfs:
    fig3, ax3 = plt.subplots(1, 1, figsize=(8, 5))
    
    # Slick, subtle hardware boundaries
    ax3.axvspan(1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax3.axvspan(32, 128, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax3.axvline(16, color='#21918c', linestyle=':', alpha=0.6)
    ax3.axvline(32, color='#440154', linestyle='--', alpha=0.6)
    
    for name, sdf in strong_dfs.items():
        layer_sz = PROBLEM_SIZES[name]['layer']
        parts_num = PROBLEM_SIZES[name]['parts']
        label_text = f"{name.split(' ')[0]} (Layer {fmt_sz(layer_sz)}, parts: {fmt_sz(parts_num)})"
        ax3.plot(sdf['total_cores'], sdf['efficiency'], marker=markers[name], color=colors[name], linewidth=2, markersize=7, label=label_text)
        
    ax3.axhline(y=1.0, color='gray', linestyle='--', label='Ideal Efficiency (1.0)')
    format_hpc_plot(ax3, 'Strong Scaling: Efficiency Across Problem Sizes', 'Number of Cores', 'Efficiency', CORE_TICKS)
    ax3.legend(loc='lower left', frameon=True, prop={'weight': 'bold', 'size': 9})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '03_strong_scaling_efficiency.png'), dpi=300)
    plt.close()

# Graph 4: Parameter Space Heatmap (Time across all combinations for Max Cores)
max_cores_df = df[df['total_cores'] == max_cores].copy()
if not max_cores_df.empty:
    fig4, ax4 = plt.subplots(1, 1, figsize=(9, 7))
    # Create a 2D matrix of time values based on Layer Size and Num Particles
    pivot_table = max_cores_df.pivot_table(index='layer_size', columns='num_particles', values='time', aggfunc='mean')
    
    # We use a LogNorm coloring because times jump exponentially
    sns.heatmap(pivot_table, cmap="magma", annot=False, ax=ax4, 
                norm=mcolors.LogNorm(vmin=pivot_table.min().min(), vmax=pivot_table.max().max()),
                cbar_kws={'label': 'Execution Time (Seconds, Log Scale)'})
    
    ax4.set_title(f'Execution Time Heatmap: Layer Size vs. Particles ({max_cores} Cores)', fontsize=14, fontweight='bold', pad=15)
    ax4.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax4.set_ylabel('Layer Size', fontsize=12, fontweight='bold')
    
    # Invert Y axis so small layers are at the bottom
    ax4.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '04_execution_time_heatmap.png'), dpi=300)
    plt.close()

# Graph 5: Parameter Space Speedup Heatmap (Max Cores vs Min Cores)
min_cores_df = df[df['total_cores'] == min_cores_global].copy()
if not max_cores_df.empty and not min_cores_df.empty:
    fig5, ax5 = plt.subplots(1, 1, figsize=(9, 7))
    
    # Merge max cores and min cores data to calculate speedup for every combination
    merged_df = pd.merge(min_cores_df, max_cores_df, on=['layer_size', 'num_particles'], suffixes=('_min', '_max'))
    merged_df['speedup'] = merged_df['time_min'] / merged_df['time_max']
    
    speedup_pivot = merged_df.pivot_table(index='layer_size', columns='num_particles', values='speedup', aggfunc='mean')
    
    # We use a standard linear mapping here since speedup scales linearly, not exponentially
    sns.heatmap(speedup_pivot, cmap="magma", annot=False, ax=ax5, 
                cbar_kws={'label': f'Speedup Factor ({max_cores} Cores vs {min_cores_global} Core)'})
    
    # Updated title to use the "128 / 1 cores" format dynamically
    ax5.set_title(f'Speedup Heatmap: Layer Size vs. Particles ({max_cores} / {min_cores_global} cores)', fontsize=14, fontweight='bold', pad=15)
    ax5.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax5.set_ylabel('Layer Size', fontsize=12, fontweight='bold')
    
    # Invert Y axis so small layers are at the bottom
    ax5.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '05_speedup_heatmap.png'), dpi=300)
    plt.close()

print("\nGraphs have been successfully generated and saved in the 'plots' directory:")
print("1. 01_strong_scaling_speedup.png")
print("2. 02_weak_scaling_execution_time.png")
print("3. 03_strong_scaling_efficiency.png")
print("4. 04_execution_time_heatmap.png")
print("5. 05_speedup_heatmap.png")