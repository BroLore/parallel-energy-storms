"""
Treemap of the sequential program's cycle counts (Test 2), as measured with
callgrind (raw dumps in ../callgrind/). Writes plots/seq_cycle_count_treemap.svg.
Requires plotly and kaleido.
"""
import os

import plotly.graph_objects as go

profiling_data = [
    {"label": "Main Function",                  "parent": "",                    "value": 57769798609},
    {"label": "Core Function",                  "parent": "Main Function",       "value": 57602643353},
    {"label": "Bombardment Phase",              "parent": "Core Function",       "value": 57601320216},
    {"label": "Update Function",                "parent": "Bombardment Phase",   "value": 48000000048},
    {"label": "Relaxation Phase",               "parent": "Core Function",       "value": 450143},
    {"label": "Maximum Search Phase",           "parent": "Core Function",       "value": 872906},

    {"label": "Absolute Distance",              "parent": "Update Function",     "value": 7200000000},
    {"label": "Attenuation Factor (sqrtf)",     "parent": "Update Function",     "value": 9600000000},
    {"label": "Energy Scaling (Divisions)",     "parent": "Update Function",     "value": 14400000000},
    {"label": "Threshold Check (if & Division)","parent": "Update Function",     "value": 9600000048},
    {"label": "Layer Value Update",             "parent": "Update Function",     "value": 4800000000},
]

# Extract the data
labels  = [item["label"] for item in profiling_data]
parents = [item["parent"] for item in profiling_data]
values  = [item["value"] for item in profiling_data]

# Create the nested Treemap
fig = go.Figure(go.Treemap(
    labels=labels,
    parents=parents,
    values=values,
    branchvalues="total",
    texttemplate="%{label}<br>%{percentRoot:.1%}",
    root_color="lightgrey"
))

fig.update_layout(margin=dict(t=50, l=25, r=25, b=25))
os.makedirs("plots", exist_ok=True)
fig.write_image("plots/seq_cycle_count_treemap.svg", scale=3)
