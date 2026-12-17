import pandas as pd
import matplotlib.pyplot as plt
import matplotlib.ticker as ticker
import os
import sys

# Usage: custom_tests_heatmap_plots.py [csv_file] [output_dir]
csv_file_path = sys.argv[1] if len(sys.argv) > 1 else 'csv_results/custom_tests_output.csv'
output_dir = sys.argv[2] if len(sys.argv) > 2 else 'plots'

try:
    df = pd.read_csv(csv_file_path)
except FileNotFoundError:
    print(f"Error: Could not find the file at {csv_file_path}")
    print("Please ensure the script is running from the correct directory.")
    sys.exit(1)

# Ensure the dataframe is sorted by total_cores
df = df.sort_values(by='total_cores')

# ==========================================
# 2. STRONG SCALING TABLE & CALCULATIONS
# ==========================================
# Fixed problem size: layer_size = 1048576, num_particles = 1048576
strong_df = df[(df['layer_size'] == 1048576) & (df['num_particles'] == 1048576)].copy()
strong_df = strong_df.sort_values(by='total_cores')

if not strong_df.empty:
    # Get the reference time for 1 core (T1)
    # Note: If 1 core isn't in your dataset, we fall back to the minimum available cores
    min_cores_strong = strong_df['total_cores'].min()
    t1_strong = strong_df[strong_df['total_cores'] == min_cores_strong]['time'].values[0]
    
    # Calculate Speedup (S = T1 / Tn) and Efficiency (E = S / n)
    # If base core is not 1, we adjust the formula to be relative to the base cores
    strong_df['speedup'] = (t1_strong / strong_df['time']) * min_cores_strong
    strong_df['efficiency'] = strong_df['speedup'] / strong_df['total_cores']

    # Sort descending based on your requested layout (128 down to 1)
    strong_df_display = strong_df.sort_values(by='total_cores', ascending=False)
    
    print("--- STRONG SCALING TABLE ---")
    strong_table = strong_df_display[['total_cores', 'num_particles', 'layer_size', 'time', 'speedup', 'efficiency']]
    print(strong_table.to_string(index=False))
    print("\n")
else:
    print("Warning: No strong scaling data found for layer_size=1048576 and num_particles=1048576.")

# ==========================================
# 3. WEAK SCALING TABLE & CALCULATIONS
# ==========================================
# Workload grows with cores. Workload per core = 8192 particles
# Target configs: (1, 8192), (4, 32768), (8, 65536), etc., all at layer_size 1048576
weak_targets = {
    1: 8192,
    4: 32768,
    8: 65536,
    16: 131072,
    32: 262144,
    64: 524288,
    128: 1048576
}

# Filter out the specific rows for weak scaling
weak_rows = []
for cores, parts in weak_targets.items():
    row = df[(df['total_cores'] == cores) & (df['num_particles'] == parts) & (df['layer_size'] == 1048576)]
    if not row.empty:
        weak_rows.append(row.iloc[0])

weak_df = pd.DataFrame(weak_rows)

if not weak_df.empty:
    # Get the reference time for 1 core (T1)
    min_cores_weak = weak_df['total_cores'].min()
    t1_weak = weak_df[weak_df['total_cores'] == min_cores_weak]['time'].values[0]
    
    # For weak scaling:
    # Efficiency is usually defined as E = T1 / Tn
    # Scaled Speedup is N * E
    weak_df['efficiency'] = t1_weak / weak_df['time']
    weak_df['speedup'] = weak_df['total_cores'] * weak_df['efficiency']
    
    # Sort descending based on your requested layout (128 down to 1)
    weak_df_display = weak_df.sort_values(by='total_cores', ascending=False)
    
    print("--- WEAK SCALING TABLE ---")
    weak_table = weak_df_display[['total_cores', 'num_particles', 'layer_size', 'time', 'speedup', 'efficiency']]
    print(weak_table.to_string(index=False))
    print("\n")
else:
     print("Warning: No weak scaling data found matching the target criteria.")

# ==========================================
# 4. PLOTTING THE GRAPHS
# ==========================================
plt.style.use('seaborn-v0_8-whitegrid')

# Create a directory for the plots
os.makedirs(output_dir, exist_ok=True)

# Define a formatter that converts numeric values to simple strings (removes scientific notation and powers)
scalar_formatter = ticker.FuncFormatter(lambda y, _: '{:g}'.format(y))

# Graph 1: Strong Scaling (Speedup vs Cores)
if not strong_df.empty:
    plt.figure(figsize=(8, 5))
    
    plt.plot(strong_df['total_cores'], strong_df['speedup'], marker='o', label='Actual Speedup', color='blue')
    # Ideal Strong Scaling Speedup is S = N (Linear)
    plt.plot(strong_df['total_cores'], strong_df['total_cores'], linestyle='--', label='Ideal Speedup', color='gray')
    
    plt.title('Strong Scaling: Speedup vs Number of Cores')
    plt.xlabel('Number of Cores')
    plt.ylabel('Speedup')
    
    # Apply log2 scales
    plt.xscale('log', base=2)
    plt.yscale('log', base=2)
    
    # Force Y-axis to display standard real numbers instead of powers
    plt.gca().yaxis.set_major_formatter(scalar_formatter)
    
    # Force specific x-ticks to appear
    ticks = [1, 4, 8, 16, 32, 64, 128]
    plt.xticks(ticks, [str(t) for t in ticks])
    
    plt.legend()
    plt.grid(True)
    plt.savefig(os.path.join(output_dir, 'strong_scaling_speedup.png'), bbox_inches='tight')
    plt.close()

# Graph 2: Weak Scaling (Time vs Cores)
# For weak scaling, ideal time stays perfectly flat.
if not weak_df.empty:
    weak_df_plot = weak_df.sort_values(by='total_cores') # Sort ascending for plotting
    
    plt.figure(figsize=(8, 5))
    plt.plot(weak_df_plot['total_cores'], weak_df_plot['time'], marker='o', label='Actual Time', color='red')
    # Ideal Weak Scaling Time is a flat line = T1
    plt.axhline(y=t1_weak, color='gray', linestyle='--', label='Ideal Time')
    
    plt.title('Weak Scaling: Execution Time vs Number of Cores')
    plt.xlabel('Number of Cores')
    plt.ylabel('Time (Seconds)')
    
    # Apply log2 scales
    plt.xscale('log', base=2)
    plt.yscale('log', base=2)
    
    # Force Y-axis to display standard real numbers instead of powers
    plt.gca().yaxis.set_major_formatter(scalar_formatter)
    
    # Force specific x-ticks to appear
    ticks = [1, 4, 8, 16, 32, 64, 128]
    plt.xticks(ticks, [str(t) for t in ticks])
    
    plt.legend()
    plt.grid(True)
    plt.savefig(os.path.join(output_dir, 'weak_scaling_time.png'), bbox_inches='tight')
    plt.close()

# Graph 3: Strong Scaling Efficiency (Efficiency vs Cores)
if not strong_df.empty:
    plt.figure(figsize=(8, 5))
    
    plt.plot(strong_df['total_cores'], strong_df['efficiency'], marker='s', label='Actual Efficiency', color='green')
    # Ideal Efficiency is 1.0 (100%)
    plt.axhline(y=1.0, color='gray', linestyle='--', label='Ideal Efficiency')
    
    plt.title('Strong Scaling: Efficiency vs Number of Cores')
    plt.xlabel('Number of Cores')
    plt.ylabel('Efficiency')
    
    # Apply log2 scales
    plt.xscale('log', base=2)
    plt.yscale('log', base=2)
    
    # Force Y-axis to display standard real numbers instead of powers
    plt.gca().yaxis.set_major_formatter(scalar_formatter)
    
    # Force specific x-ticks to appear
    ticks = [1, 4, 8, 16, 32, 64, 128]
    plt.xticks(ticks, [str(t) for t in ticks])
    
    plt.legend()
    plt.grid(True)
    plt.savefig(os.path.join(output_dir, 'strong_scaling_efficiency.png'), bbox_inches='tight')
    plt.close()

print(f"Graphs have been successfully generated and saved as PNG files in '{output_dir}':")
print(f"- {output_dir}/strong_scaling_speedup.png")
print(f"- {output_dir}/weak_scaling_time.png")
print(f"- {output_dir}/strong_scaling_efficiency.png")