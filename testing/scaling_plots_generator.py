import pandas as pd
import seaborn as sns
import matplotlib.pyplot as plt
import matplotlib.font_manager as font_manager
from pathlib import Path

# 1. Load the data
df = pd.read_csv('testing/cuda-testing/plots/test_prof_times_speedup.csv')

# --- DATA PREPARATION ---
test_labels = {
    '2': 'Test 2',
    '7': 'Test 7',
    '8': 'Test 8'
}
df['test_num'] = df['test_num'].astype(str).map(test_labels)

ordered_labels = list(test_labels.values())
df['test_num'] = pd.Categorical(df['test_num'], categories=ordered_labels, ordered=True)

# --- GLOBAL STYLE SETTINGS ---
sns.set_theme(style="white", context="paper")

# ==========================================
# CHART 1: CUDA Execution Time
# ==========================================
cuda_df = df[df['type'] == 'cuda'].copy()
cuda_df['time_ms'] = cuda_df['time'] * 1000

fig1, ax1 = plt.subplots(1, 1, figsize=(4, 3)) 

# Draw the plot
sns.barplot(
    data=cuda_df, 
    x='test_num', 
    y='time_ms', 
    hue='test_num',
    palette='magma',   
    edgecolor='black', # Change this to 'none' if you want to remove the border on the bars
    linewidth=1.2,     
    legend=False,
    ax=ax1
)

# Custom faint dotted grid
ax1.grid(True, linestyle=':', alpha=0.5, color='gray')
ax1.set_axisbelow(True) 

# Enable tick marks and INCREASE tick label size
ax1.tick_params(bottom=True, left=True, color='black', labelsize=11)

# REMOVE CHART BOUNDARIES (Spines)
# This removes the top, right, and left borders, leaving just the bottom axis line
sns.despine(ax=ax1, top=True, right=True, left=True)

# Bold Title and Labels
ax1.set_title('CUDA - Execution Time Across Datasets', fontsize=14, fontweight='bold', pad=15)
ax1.set_xlabel('Dataset', fontsize=12, fontweight='bold') 
ax1.set_ylabel('Execution Time (ms)', fontsize=12, fontweight='bold')

# Add the bold numbers on top of the bars
for container in ax1.containers:
    ax1.bar_label(container, fmt='%.1f', padding=3, fontweight='bold', fontsize=12)

# Extend Y-axis slightly so labels don't clip the top
ax1.margins(y=0.15) 

plt.tight_layout()
plt.savefig('testing/cuda-testing/plots/cuda_execution_time.pdf', dpi=300, bbox_inches='tight')
plt.show()


# ==========================================
# CHART 2: Speedup (Sequential / CUDA)
# ==========================================
means = df.groupby(['test_num', 'type'], observed=False)['time'].mean().unstack().reset_index()
means['speedup'] = means['seq'] / means['cuda']

fig2, ax2 = plt.subplots(1, 1, figsize=(4, 3))

# Draw the plot
sns.barplot(
    data=means, 
    x='test_num', 
    y='speedup', 
    hue='test_num',
    palette='magma',   
    edgecolor='black', # Change this to 'none' if you want to remove the border on the bars
    linewidth=1.2,     
    legend=False,
    ax=ax2
)

# Custom faint dotted grid
ax2.grid(True, linestyle=':', alpha=0.5, color='gray')
ax2.set_axisbelow(True)

# Enable tick marks and INCREASE tick label size
ax2.tick_params(bottom=True, left=True, color='black', labelsize=11)

# REMOVE CHART BOUNDARIES (Spines)
# This removes the top, right, and left borders
sns.despine(ax=ax2, top=True, right=True, left=True)

# Bold Title and Labels
ax2.set_title('CUDA - Speedup Across Datasets', fontsize=14, fontweight='bold', pad=15)
ax2.set_xlabel('Dataset', fontsize=12, fontweight='bold')
ax2.set_ylabel('Speedup Factor (Seq / CUDA)', fontsize=12, fontweight='bold')

# Add the bold numbers on top of the bars with an 'x' suffix
for container in ax2.containers:
    ax2.bar_label(container, fmt='%.1fx', padding=3, fontweight='bold', fontsize=12)

# Extend Y-axis slightly so labels don't clip the top
ax2.margins(y=0.15)

plt.tight_layout()
plt.savefig('testing/cuda-testing/plots/speedup_chart.pdf', dpi=300, bbox_inches='tight')
plt.show()