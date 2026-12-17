import sys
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
# Usage: custom_tests_scaling_plots.py [csv_file] [output_dir]
CSV_FILE_PATH = sys.argv[1] if len(sys.argv) > 1 else 'csv_results/custom_tests_output.csv'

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

# Layer sizes to include in weak scaling (power-of-two sweep)
WEAK_LAYER_SIZES = [16384, 131072, 524288, 1048576]

OUTPUT_DIR = sys.argv[2] if len(sys.argv) > 2 else 'plots'
os.makedirs(OUTPUT_DIR, exist_ok=True)

CORE_TICKS = [1, 2, 4, 8, 16, 32, 64, 128]

sns.set_theme(style="white", context="paper")

def format_hpc_plot(ax, title, xlabel, ylabel, x_ticks=None, log_x=True, log_y=False):
    """Helper function to keep plotting code consistent."""
    ax.grid(True, linestyle=':', alpha=0.5, color='gray')
    ax.set_axisbelow(True) 
    ax.tick_params(bottom=True, left=True, color='black', labelsize=9)
    # left=False ensures the y-axis line stays visible
    sns.despine(ax=ax, top=True, right=True, left=False)
    ax.set_title(title, fontsize=11, fontweight='bold', pad=10)
    ax.set_xlabel(xlabel, fontsize=10, fontweight='bold')
    ax.set_ylabel(ylabel, fontsize=10, fontweight='bold')
    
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
        p = sdf['total_cores'] / min_c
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
weak_dfs = {}
weak_baselines = {}

for layer_size in WEAK_LAYER_SIZES:
    weak_dfs_list = []
    for cores, parts in weak_targets.items():
        mask = (df['total_cores'] == cores) & (df['num_particles'] == parts) & (df['layer_size'] == layer_size)
        weak_dfs_list.append(df[mask])

    layer_df = pd.concat(weak_dfs_list, ignore_index=True)
    if not layer_df.empty:
        min_cores_weak = layer_df['total_cores'].min()
        t_base_weak = layer_df[layer_df['total_cores'] == min_cores_weak]['time'].mean()
        layer_df['efficiency'] = t_base_weak / layer_df['time']
        layer_df['speedup'] = layer_df['total_cores'] * layer_df['efficiency']

        weak_dfs[layer_size] = layer_df
        weak_baselines[layer_size] = t_base_weak

if weak_dfs:
    print("\n--- WEAK SCALING TABLE (Layer Sweep) ---")
    weak_df = pd.concat(weak_dfs.values(), ignore_index=True)
    summary_weak = weak_df.groupby(['layer_size', 'total_cores', 'num_particles'], as_index=False)[['time', 'speedup', 'efficiency']].mean()
    summary_weak = summary_weak.sort_values(by=['layer_size', 'total_cores'], ascending=[False, False])
    print(summary_weak.to_string(index=False))

# ==========================================
# 4. PLOTTING THE GRAPHS
# ==========================================
colors = {
    'Small (16K)': '#5ec962',    
    'Medium (131K)': '#21918c',  
    'Large (1M)': '#440154',     
    'Layer-Bound': '#fca50a',    
    'Part-Bound': '#c51b8a'      
}
markers = {
    'Small (16K)': '^', 
    'Medium (131K)': 's', 
    'Large (1M)': 'o',
    'Layer-Bound': 'v',
    'Part-Bound': 'D'
}

weak_layer_styles = {
    16384:  {'color': colors['Small (16K)'], 'marker': '^'},
    131072: {'color': colors['Medium (131K)'], 'marker': 's'},
    524288: {'color': '#3b528b', 'marker': 'D'},
    1048576:{'color': colors['Large (1M)'], 'marker': 'o'}
}

# Graph 1: Strong Scaling (Speedup)
if strong_dfs:
    fig1, ax1 = plt.subplots(1, 1, figsize=(5, 3.5)) # Two-column optimized size
    
    ax1.axvspan(0.1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax1.axvspan(32, 1000, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax1.axvline(16, color='#21918c', linestyle=':', alpha=0.6, label='Socket Boundary (16)')
    ax1.axvline(32, color='#440154', linestyle='--', alpha=0.6, label='Node Boundary (32)')
    
    for name, sdf in strong_dfs.items():
        layer_sz = PROBLEM_SIZES[name]['layer']
        parts_num = PROBLEM_SIZES[name]['parts']
        label_text = f"{name.split(' ')[0]} (L = {fmt_sz(layer_sz)}, P = {fmt_sz(parts_num)})"
        sns.lineplot(data=sdf, x='total_cores', y='speedup', ax=ax1, marker=markers[name], color=colors[name], errorbar='sd', label=label_text, linewidth=1.5, markersize=5)
    
    ideal_cores = np.linspace(min_cores_global, max_cores, 100)
    ax1.plot(ideal_cores, ideal_cores, linestyle='--', color='gray', label='Ideal Speedup')
    
    format_hpc_plot(ax1, 'Strong Scaling: Speedup Across Problem Sizes', 'Number of Cores', 'Speedup Factor', CORE_TICKS)
    ax1.legend(loc='upper left', frameon=True, prop={'weight': 'bold', 'size': 7})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '01_strong_scaling_speedup.png'), dpi=300)
    plt.close()

# Graph 2: Weak Scaling (Time)
if weak_dfs:
    fig2, ax2 = plt.subplots(1, 1, figsize=(5, 3.5)) # Two-column optimized size
    
    ax2.axvspan(0.1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax2.axvspan(32, 1000, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax2.axvline(16, color='#21918c', linestyle=':', alpha=0.6, label='Socket Boundary (16)')
    ax2.axvline(32, color='#440154', linestyle='--', alpha=0.6, label='Node Boundary (32)')
    
    weak_all_df = pd.concat(weak_dfs.values(), ignore_index=True)
    x_ticks_weak = sorted(weak_all_df['total_cores'].unique())
    format_hpc_plot(ax2, 'Weak Scaling: Execution Time vs. Core Count', 'Cores & Particles', 'Time (Seconds)', x_ticks_weak)

    ax2.set_xticks(x_ticks_weak)
    ax2.set_xticklabels([f"C={c}" for c in x_ticks_weak])

    core_particles = {cores: parts for cores, parts in weak_targets.items()}
    particle_labels = []
    for c in x_ticks_weak:
        parts = core_particles.get(c, int(weak_all_df[weak_all_df['total_cores'] == c]['num_particles'].mean()))
        particle_labels.append(f"P={fmt_sz(int(parts))}")

    for layer_size, layer_df in weak_dfs.items():
        style = weak_layer_styles.get(layer_size, {'color': '#444444', 'marker': 'o'})
        label_text = f"Layer = {fmt_sz(layer_size)}"
        sns.lineplot(data=layer_df, x='total_cores', y='time', ax=ax2, marker=style['marker'], color=style['color'], errorbar='sd', label=label_text, linewidth=1.5, markersize=5)
        if layer_size in weak_baselines:
            ax2.axhline(y=weak_baselines[layer_size], color=style['color'], linestyle='--', alpha=0.25)
    ax2_top = ax2.twiny()
    ax2_top.set_xscale('log', base=2)
    ax2_top.set_xlim(ax2.get_xlim())
    ax2_top.set_xticks(x_ticks_weak)
    ax2_top.set_xticklabels(particle_labels)
    ax2_top.set_xlabel("", fontsize=10, fontweight='bold')
    
    ax2.set_ylim(bottom=max(0, min(weak_all_df['time']) * 0.8))
    ax2.legend(loc='lower left', frameon=True, prop={'weight': 'bold', 'size': 7})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '02_weak_scaling_execution_time.png'), dpi=300)
    plt.close()

# Graph 3: Strong Scaling Efficiency
if strong_dfs:
    fig3, ax3 = plt.subplots(1, 1, figsize=(5, 3.5)) # Two-column optimized size
    
    ax3.axvspan(0.1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax3.axvspan(32, 1000, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax3.axvline(16, color='#21918c', linestyle=':', alpha=0.6)
    ax3.axvline(32, color='#440154', linestyle='--', alpha=0.6)
    
    for name, sdf in strong_dfs.items():
        layer_sz = PROBLEM_SIZES[name]['layer']
        parts_num = PROBLEM_SIZES[name]['parts']
        label_text = f"{name.split(' ')[0]} (L = {fmt_sz(layer_sz)}, P = {fmt_sz(parts_num)})"
        sns.lineplot(data=sdf, x='total_cores', y='efficiency', ax=ax3, marker=markers[name], color=colors[name], errorbar='sd', label=label_text, linewidth=1.5, markersize=5)
        
    ax3.axhline(y=1.0, color='gray', linestyle='--', label='Ideal Efficiency (1.0)')
    format_hpc_plot(ax3, 'Strong Scaling: Efficiency Across Problem Sizes', 'Number of Cores', 'Efficiency', CORE_TICKS)
    ax3.legend(loc='lower left', frameon=True, prop={'weight': 'bold', 'size': 7})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '03_strong_scaling_efficiency.png'), dpi=300)
    plt.close()

# Graph 4: Weak Scaling Efficiency
if weak_dfs:
    fig4, ax4 = plt.subplots(1, 1, figsize=(5, 3.5)) # Two-column optimized size
    
    ax4.axvspan(0.1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax4.axvspan(32, 1000, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax4.axvline(16, color='#21918c', linestyle=':', alpha=0.6)
    ax4.axvline(32, color='#440154', linestyle='--', alpha=0.6)
    
    ax4.axhline(y=1.0, color='gray', linestyle='--', label='Ideal Efficiency (1.0)')

    format_hpc_plot(ax4, 'Weak Scaling: Efficiency vs. Core Count', 'Cores & Particles', 'Efficiency', x_ticks_weak)

    ax4.set_xticks(x_ticks_weak)
    ax4.set_xticklabels([f"C={c}" for c in x_ticks_weak])

    for layer_size, layer_df in weak_dfs.items():
        style = weak_layer_styles.get(layer_size, {'color': '#444444', 'marker': 'o'})
        label_text = f"Layer = {fmt_sz(layer_size)}"
        sns.lineplot(data=layer_df, x='total_cores', y='efficiency', ax=ax4, marker=style['marker'], color=style['color'], errorbar='sd', label=label_text, linewidth=1.5, markersize=5)

    ax4_top = ax4.twiny()
    ax4_top.set_xscale('log', base=2)
    ax4_top.set_xlim(ax4.get_xlim())
    ax4_top.set_xticks(x_ticks_weak)
    ax4_top.set_xticklabels(particle_labels)
    ax4_top.set_xlabel("", fontsize=10, fontweight='bold')
    ax4.legend(loc='lower left', frameon=True, prop={'weight': 'bold', 'size': 7})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '04_weak_scaling_efficiency.png'), dpi=300)
    plt.close()

# Graph 5: Parameter Space Speedup Heatmap (Max Cores vs Min Cores)
min_cores_df = df[df['total_cores'] == min_cores_global].copy()
max_cores_df = df[df['total_cores'] == max_cores].copy()
if not max_cores_df.empty and not min_cores_df.empty:
    fig5, ax5 = plt.subplots(1, 1, figsize=(9, 7))
    
    merged_df = pd.merge(min_cores_df, max_cores_df, on=['layer_size', 'num_particles'], suffixes=('_min', '_max'))
    merged_df['speedup'] = merged_df['time_min'] / merged_df['time_max']
    speedup_pivot = merged_df.pivot_table(index='layer_size', columns='num_particles', values='speedup', aggfunc='mean')
    
    sns.heatmap(speedup_pivot, cmap="magma", annot=True, fmt=".1f", annot_kws={"size": 9}, ax=ax5, square=True)
    
    cbar5 = ax5.collections[0].colorbar
    cbar5.set_label(f'Speedup Factor ({max_cores} Cores vs {min_cores_global} Core)', fontweight='bold', fontsize=12)
    
    ax5.set_title(f'Speedup Heatmap: Layer Size vs. Particles ({max_cores} / {min_cores_global} cores)', fontsize=14, fontweight='bold', pad=15)
    ax5.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax5.set_ylabel('Layer Size', fontsize=12, fontweight='bold')
    
    ax5.set_xticklabels([fmt_sz(int(float(x.get_text()))) for x in ax5.get_xticklabels()])
    ax5.set_yticklabels([fmt_sz(int(float(y.get_text()))) for y in ax5.get_yticklabels()])
    
    ax5.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '05_speedup_heatmap.png'), dpi=300, bbox_inches='tight', pad_inches=0.05)
    plt.close()

# Graph 5b: Parameter Space Efficiency Heatmap (Max Cores vs Min Cores)
if not max_cores_df.empty and not min_cores_df.empty:
    fig5b, ax5b = plt.subplots(1, 1, figsize=(9, 7))

    merged_eff_df = pd.merge(min_cores_df, max_cores_df, on=['layer_size', 'num_particles'], suffixes=('_min', '_max'))
    merged_eff_df['speedup'] = merged_eff_df['time_min'] / merged_eff_df['time_max']
    merged_eff_df['efficiency'] = merged_eff_df['speedup'] / (max_cores / min_cores_global)
    efficiency_pivot = merged_eff_df.pivot_table(index='layer_size', columns='num_particles', values='efficiency', aggfunc='mean')

    sns.heatmap(efficiency_pivot, cmap="magma", annot=True, fmt=".2f", annot_kws={"size": 9}, ax=ax5b, square=True)

    cbar5b = ax5b.collections[0].colorbar
    cbar5b.set_label(f'Efficiency ({max_cores} vs {min_cores_global} cores)', fontweight='bold', fontsize=12)

    ax5b.set_title(f'Efficiency Heatmap: Layer Size vs. Particles ({max_cores} / {min_cores_global} cores)', fontsize=14, fontweight='bold', pad=15)
    ax5b.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax5b.set_ylabel('Layer Size', fontsize=12, fontweight='bold')

    ax5b.set_xticklabels([fmt_sz(int(float(x.get_text()))) for x in ax5b.get_xticklabels()])
    ax5b.set_yticklabels([fmt_sz(int(float(y.get_text()))) for y in ax5b.get_yticklabels()])

    ax5b.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '05b_efficiency_heatmap.png'), dpi=300, bbox_inches='tight', pad_inches=0.05)
    plt.close()

# Graph 5c+: Efficiency Heatmaps by Core Ratio (Base vs 1/2, 1/4, ...)
EFFICIENCY_RATIO_DENOMS = [2, 4, 8, 16, 32, 64, 128]
base_cores = min_cores_global
base_cores_df = df[df['total_cores'] == base_cores].copy()
if not base_cores_df.empty:
    for denom in EFFICIENCY_RATIO_DENOMS:
        target_cores = base_cores * denom
        target_cores_df = df[df['total_cores'] == target_cores].copy()
        if target_cores_df.empty:
            continue

        fig5c, ax5c = plt.subplots(1, 1, figsize=(9, 7))

        merged_ratio_df = pd.merge(base_cores_df, target_cores_df, on=['layer_size', 'num_particles'], suffixes=('_base', '_target'))
        merged_ratio_df['speedup'] = merged_ratio_df['time_base'] / merged_ratio_df['time_target']
        merged_ratio_df['efficiency'] = merged_ratio_df['speedup'] / (target_cores / base_cores)
        efficiency_ratio_pivot = merged_ratio_df.pivot_table(index='layer_size', columns='num_particles', values='efficiency', aggfunc='mean')

        sns.heatmap(efficiency_ratio_pivot, cmap="magma", annot=True, fmt=".2f", annot_kws={"size": 9}, ax=ax5c, square=True)

        cbar5c = ax5c.collections[0].colorbar
        cbar5c.set_label(f'Efficiency (1 Core vs. {denom} Cores)', fontweight='bold', fontsize=12)

        ax5c.set_title(f'Efficiency Heatmap: Layer Size vs. Particles (1 / {denom} cores)', fontsize=14, fontweight='bold', pad=15)
        ax5c.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
        ax5c.set_ylabel('Layer Size', fontsize=12, fontweight='bold')

        ax5c.set_xticklabels([fmt_sz(int(float(x.get_text()))) for x in ax5c.get_xticklabels()])
        ax5c.set_yticklabels([fmt_sz(int(float(y.get_text()))) for y in ax5c.get_yticklabels()])

        ax5c.invert_yaxis()
        plt.tight_layout()
        plt.savefig(os.path.join(OUTPUT_DIR, f'05c_efficiency_heatmap_ratio_1_{denom}.png'), dpi=300, bbox_inches='tight', pad_inches=0.05)
        plt.close()

# Define NODE_CORES for Graph 6 and Graph 7
NODE_CORES = 32
node_cores_df = df[df['total_cores'] == NODE_CORES].copy()

# Graph 6: Parameter Space Multi-Node Speedup Heatmap (Max Cores vs 32 Cores)
if not max_cores_df.empty and not node_cores_df.empty and max_cores > NODE_CORES:
    fig6, ax6 = plt.subplots(1, 1, figsize=(9, 7))
    
    merged_node_df = pd.merge(node_cores_df, max_cores_df, on=['layer_size', 'num_particles'], suffixes=('_node', '_max'))
    merged_node_df['speedup'] = merged_node_df['time_node'] / merged_node_df['time_max']
    speedup_node_pivot = merged_node_df.pivot_table(index='layer_size', columns='num_particles', values='speedup', aggfunc='mean')
    
    sns.heatmap(speedup_node_pivot, cmap="magma", annot=True, fmt=".1f", annot_kws={"size": 9}, ax=ax6, square=True)
    
    cbar6 = ax6.collections[0].colorbar
    cbar6.set_label(f'Speedup Factor ({max_cores} Cores vs {NODE_CORES} Cores)', fontweight='bold', fontsize=12)
    
    ax6.set_title(f'Inter-Node Speedup Heatmap: Layer Size vs. Particles ({max_cores} / {NODE_CORES} cores)', fontsize=14, fontweight='bold', pad=15)
    ax6.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax6.set_ylabel('Layer Size', fontsize=12, fontweight='bold')
    
    ax6.set_xticklabels([fmt_sz(int(float(x.get_text()))) for x in ax6.get_xticklabels()])
    ax6.set_yticklabels([fmt_sz(int(float(y.get_text()))) for y in ax6.get_yticklabels()])
    
    ax6.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '06_inter_node_speedup_heatmap.png'), dpi=300, bbox_inches='tight', pad_inches=0.05)
    plt.close()

# Graph 6b: Parameter Space Multi-Node Efficiency Heatmap (Max Cores vs 32 Cores)
if not max_cores_df.empty and not node_cores_df.empty and max_cores > NODE_CORES:
    fig6b, ax6b = plt.subplots(1, 1, figsize=(9, 7))

    merged_node_eff_df = pd.merge(node_cores_df, max_cores_df, on=['layer_size', 'num_particles'], suffixes=('_node', '_max'))
    merged_node_eff_df['speedup'] = merged_node_eff_df['time_node'] / merged_node_eff_df['time_max']
    merged_node_eff_df['efficiency'] = merged_node_eff_df['speedup'] / (max_cores / NODE_CORES)
    efficiency_node_pivot = merged_node_eff_df.pivot_table(index='layer_size', columns='num_particles', values='efficiency', aggfunc='mean')

    sns.heatmap(efficiency_node_pivot, cmap="magma", annot=True, fmt=".2f", annot_kws={"size": 9}, ax=ax6b, square=True)

    cbar6b = ax6b.collections[0].colorbar
    cbar6b.set_label(f'Efficiency ({max_cores} vs {NODE_CORES} cores)', fontweight='bold', fontsize=12)

    ax6b.set_title(f'Inter-Node Efficiency Heatmap: Layer Size vs. Particles ({max_cores} / {NODE_CORES} cores)', fontsize=14, fontweight='bold', pad=15)
    ax6b.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax6b.set_ylabel('Layer Size', fontsize=12, fontweight='bold')

    ax6b.set_xticklabels([fmt_sz(int(float(x.get_text()))) for x in ax6b.get_xticklabels()])
    ax6b.set_yticklabels([fmt_sz(int(float(y.get_text()))) for y in ax6b.get_yticklabels()])

    ax6b.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '06b_inter_node_efficiency_heatmap.png'), dpi=300, bbox_inches='tight', pad_inches=0.05)
    plt.close()

# Graph 7: Parameter Space Intra-Node Speedup Heatmap (32 Cores vs Min Cores)
if not node_cores_df.empty and not min_cores_df.empty and NODE_CORES > min_cores_global:
    fig7, ax7 = plt.subplots(1, 1, figsize=(9, 7))
    
    merged_intra_df = pd.merge(min_cores_df, node_cores_df, on=['layer_size', 'num_particles'], suffixes=('_min', '_node'))
    merged_intra_df['speedup'] = merged_intra_df['time_min'] / merged_intra_df['time_node']
    speedup_intra_pivot = merged_intra_df.pivot_table(index='layer_size', columns='num_particles', values='speedup', aggfunc='mean')
    
    sns.heatmap(speedup_intra_pivot, cmap="magma", annot=True, fmt=".1f", annot_kws={"size": 9}, ax=ax7, square=True)
    
    cbar7 = ax7.collections[0].colorbar
    cbar7.set_label(f'Speedup Factor ({NODE_CORES} Cores vs {min_cores_global} Core)', fontweight='bold', fontsize=12)
    
    ax7.set_title(f'Intra-Node Speedup Heatmap: Layer Size vs. Particles ({NODE_CORES} / {min_cores_global} cores)', fontsize=14, fontweight='bold', pad=15)
    ax7.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax7.set_ylabel('Layer Size', fontsize=12, fontweight='bold')
    
    ax7.set_xticklabels([fmt_sz(int(float(x.get_text()))) for x in ax7.get_xticklabels()])
    ax7.set_yticklabels([fmt_sz(int(float(y.get_text()))) for y in ax7.get_yticklabels()])
    
    ax7.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '07_intra_node_speedup_heatmap.png'), dpi=300, bbox_inches='tight', pad_inches=0.05)
    plt.close()

# Graph 7b: Parameter Space Intra-Node Efficiency Heatmap (32 Cores vs Min Cores)
if not node_cores_df.empty and not min_cores_df.empty and NODE_CORES > min_cores_global:
    fig7b, ax7b = plt.subplots(1, 1, figsize=(9, 7))

    merged_intra_eff_df = pd.merge(min_cores_df, node_cores_df, on=['layer_size', 'num_particles'], suffixes=('_min', '_node'))
    merged_intra_eff_df['speedup'] = merged_intra_eff_df['time_min'] / merged_intra_eff_df['time_node']
    merged_intra_eff_df['efficiency'] = merged_intra_eff_df['speedup'] / (NODE_CORES / min_cores_global)
    efficiency_intra_pivot = merged_intra_eff_df.pivot_table(index='layer_size', columns='num_particles', values='efficiency', aggfunc='mean')

    sns.heatmap(efficiency_intra_pivot, cmap="magma", annot=True, fmt=".2f", annot_kws={"size": 9}, ax=ax7b, square=True)

    cbar7b = ax7b.collections[0].colorbar
    cbar7b.set_label(f'Efficiency ({NODE_CORES} vs {min_cores_global} cores)', fontweight='bold', fontsize=12)

    ax7b.set_title(f'Intra-Node Efficiency Heatmap: Layer Size vs. Particles ({NODE_CORES} / {min_cores_global} cores)', fontsize=14, fontweight='bold', pad=15)
    ax7b.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax7b.set_ylabel('Layer Size', fontsize=12, fontweight='bold')

    ax7b.set_xticklabels([fmt_sz(int(float(x.get_text()))) for x in ax7b.get_xticklabels()])
    ax7b.set_yticklabels([fmt_sz(int(float(y.get_text()))) for y in ax7b.get_yticklabels()])

    ax7b.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '07b_intra_node_efficiency_heatmap.png'), dpi=300, bbox_inches='tight', pad_inches=0.05)
    plt.close()

# Graph 9: Execution Time Heatmap (128 Cores)
TARGET_CORES = 128
target_cores_df = df[df['total_cores'] == TARGET_CORES].copy()
if not target_cores_df.empty:
    fig9, ax9 = plt.subplots(1, 1, figsize=(9, 7))

    time_pivot = target_cores_df.pivot_table(index='layer_size', columns='num_particles', values='time', aggfunc='mean')

    # Times span about three orders of magnitude and both axes double at each
    # step, so the color scale is logarithmic too: on a linear scale almost
    # every cell sits at the dark end and only the top-right corner shows contrast.
    norm9 = mcolors.LogNorm(vmin=time_pivot.min().min(), vmax=time_pivot.max().max())
    sns.heatmap(time_pivot, cmap="magma", norm=norm9, annot=True, fmt=".3f", annot_kws={"size": 9}, ax=ax9, square=True)

    # Black numbers on the bright (orange to yellow) cells, white elsewhere;
    # same cut-off as the CUDA heatmap.
    for text in ax9.texts:
        x, y = text.get_position()
        value = time_pivot.iloc[int(y), int(x)]
        text.set_color('black' if norm9(value) >= 0.74 else 'white')

    cbar9 = ax9.collections[0].colorbar
    cbar9.ax.yaxis.set_major_locator(ticker.LogLocator(base=10))
    cbar9.ax.yaxis.set_major_formatter(ticker.FuncFormatter(lambda v, _: f"{v:g}"))
    cbar9.set_label('Execution Time (Seconds, log scale)', fontweight='bold', fontsize=12)

    ax9.set_title(f'Execution Time Heatmap: Layer Size vs. Particles ({TARGET_CORES} cores)', fontsize=14, fontweight='bold', pad=15)
    ax9.set_xlabel('Number of Particles', fontsize=12, fontweight='bold')
    ax9.set_ylabel('Layer Size', fontsize=12, fontweight='bold')

    ax9.set_xticklabels([fmt_sz(int(float(x.get_text()))) for x in ax9.get_xticklabels()])
    ax9.set_yticklabels([fmt_sz(int(float(y.get_text()))) for y in ax9.get_yticklabels()])

    ax9.invert_yaxis()
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '09_execution_time_heatmap_128_cores.png'), dpi=300, bbox_inches='tight', pad_inches=0.05)
    plt.close()

# Graph 8: Karp-Flatt Metric
if strong_dfs:
    fig8, ax8 = plt.subplots(1, 1, figsize=(5, 3.5)) # Two-column optimized size
    
    ax8.axvspan(0.1, 32, color='#21918c', alpha=0.08, label='Intra-Node (Fast)')
    ax8.axvspan(32, 1000, color='#440154', alpha=0.08, label='Inter-Node (Network)')
    ax8.axvline(16, color='#21918c', linestyle=':', alpha=0.6)
    ax8.axvline(32, color='#440154', linestyle='--', alpha=0.6)
    
    for name, sdf in strong_dfs.items():
        layer_sz = PROBLEM_SIZES[name]['layer']
        parts_num = PROBLEM_SIZES[name]['parts']
        label_text = f"{name.split(' ')[0]} (Layer {fmt_sz(layer_sz)}, parts: {fmt_sz(parts_num)})"
        
        kf_data = sdf.dropna(subset=['karp_flatt'])
        if not kf_data.empty:
            sns.lineplot(data=kf_data, x='total_cores', y='karp_flatt', ax=ax8, marker=markers[name], color=colors[name], errorbar='sd', label=label_text, linewidth=1.5, markersize=5)
        
    format_hpc_plot(ax8, 'Karp-Flatt Metric: Serial Fraction vs. Core Count', 'Number of Cores', 'Karp-Flatt Metric (e)', CORE_TICKS)
    ax8.legend(loc='center left', frameon=True, prop={'weight': 'bold', 'size': 7})
    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, '08_karp_flatt_metric.png'), dpi=300)
    plt.close()