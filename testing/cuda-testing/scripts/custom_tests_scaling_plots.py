"""
CUDA execution time (and, when sequential rows are present, speedup) on the
"diagonal" of the custom test suite, where layer size and particle count grow
together.

Usage: custom_tests_scaling_plots.py [csv_file] [output_dir]

The CSV needs the columns type,test_num,time. Rows with type == 'cuda' feed the
execution-time chart; the speedup chart also needs rows with type == 'seq'
(the sequential program timed on the same tests) and is skipped without them.
"""
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd
import seaborn as sns

csv_file = sys.argv[1] if len(sys.argv) > 1 else 'csv_results/custom_tests_output.csv'
output_dir = sys.argv[2] if len(sys.argv) > 2 else 'plots'
os.makedirs(output_dir, exist_ok=True)

# 1. Load the data
df = pd.read_csv(csv_file)

# --- DATA PREPARATION ---
test_labels = {
    '1': '2048',
    '12': '4096',
    '23': '8192',
    '34': '16384',
    '45': '32768',
    '56': '65536',
    '67': '131072',
    '89': '524288',
    '100': '1048576'
}
df['test_num'] = df['test_num'].astype(str).map(test_labels)

# Convert to categorical to strictly enforce the order in all plots
ordered_labels = list(test_labels.values())
df['test_num'] = pd.Categorical(df['test_num'], categories=ordered_labels, ordered=True)

# ==========================================
# CHART 1: CUDA Execution Time
# ==========================================
cuda_df = df[df['type'] == 'cuda'].copy()
cuda_df['time_ms'] = cuda_df['time'] * 1000

fig1, ax1 = plt.subplots(1, 1, figsize=(4, 3)) 

# Draw the plot with black trim and the magma palette
sns.barplot(
    data=cuda_df, 
    x='test_num', 
    y='time_ms', 
    hue='test_num',
    palette='magma',   
    edgecolor='black', 
    linewidth=1.2,     
    legend=False,
    ax=ax1
)

# Custom faint dotted grid
ax1.grid(True, linestyle=':', alpha=0.5, color='gray')
ax1.set_axisbelow(True) 

# Enable tick marks and INCREASE tick label size
ax1.tick_params(bottom=True, left=True, color='black', labelsize=11)

# Bold Title and Labels (INCREASED FONT SIZES)
ax1.set_title('CUDA - Execution Time Across Datasets', fontsize=14, fontweight='bold', pad=15)
ax1.set_xlabel('Dataset', fontsize=12, fontweight='bold') 
ax1.set_ylabel('Execution Time (ms)', fontsize=12, fontweight='bold')

# Add the bold numbers on top of the bars (INCREASED FONT SIZES)
for container in ax1.containers:
    ax1.bar_label(container, fmt='%.1f', padding=3, fontweight='bold', fontsize=12)

# Extend Y-axis slightly so labels don't clip the top
ax1.margins(y=0.15) 

plt.tight_layout()
plt.savefig(os.path.join(output_dir, 'custom_cuda_execution_time.pdf'), dpi=300, bbox_inches='tight')
plt.close(fig1)


# ==========================================
# CHART 2: Speedup (Sequential / CUDA)
# ==========================================
if not (df['type'] == 'seq').any():
    print("No 'seq' rows in the CSV: skipping the speedup chart.")
    sys.exit(0)

means = df.groupby(['test_num', 'type'], observed=False)['time'].mean().unstack().reset_index()
means['speedup'] = means['seq'] / means['cuda']

fig2, ax2 = plt.subplots(1, 1, figsize=(4, 3))

# Draw the plot with black trim and the magma palette
sns.barplot(
    data=means, 
    x='test_num', 
    y='speedup', 
    hue='test_num',
    palette='magma',   
    edgecolor='black', 
    linewidth=1.2,     
    legend=False,
    ax=ax2
)

# Custom faint dotted grid
ax2.grid(True, linestyle=':', alpha=0.5, color='gray')
ax2.set_axisbelow(True)

# Enable tick marks and INCREASE tick label size
ax2.tick_params(bottom=True, left=True, color='black', labelsize=11)

# Bold Title and Labels (INCREASED FONT SIZES)
ax2.set_title('CUDA - Speedup Across Datasets', fontsize=14, fontweight='bold', pad=15)
ax2.set_xlabel('Dataset', fontsize=12, fontweight='bold')
ax2.set_ylabel('Speedup Factor (Seq / CUDA)', fontsize=12, fontweight='bold')

# Add the bold numbers on top of the bars with an 'x' suffix (INCREASED FONT SIZES)
for container in ax2.containers:
    ax2.bar_label(container, fmt='%.1fx', padding=3, fontweight='bold', fontsize=12)

# Extend Y-axis slightly so labels don't clip the top
ax2.margins(y=0.15)

plt.tight_layout()
plt.savefig(os.path.join(output_dir, 'custom_speedup_chart.pdf'), dpi=300, bbox_inches='tight')
plt.close(fig2)
