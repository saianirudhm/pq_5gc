#!/usr/bin/env python3
"""
Plot CPU utilization summary for all PQC combinations.
Creates stacked bar plot showing startup and registration CPU times.
"""

import pandas as pd
import matplotlib
import matplotlib.pyplot as plt
import numpy as np
import sys
import os

# Use Type 42 (TrueType) fonts for publication-quality outputs
matplotlib.rcParams['pdf.fonttype'] = 42
matplotlib.rcParams['ps.fonttype'] = 42

def load_cpu_summary(summary_file='2_cpu_results/summary_total.csv'):
    """Load the total summary CSV."""
    df = pd.read_csv(summary_file)
    return df

def plot_cpu_stacked(df, dsas, kems):
    """Create grouped stacked bar plot for CPU utilization."""
    
    fig, ax = plt.subplots(figsize=(14, 7))
    
    # Set up bar positions
    x = np.arange(len(dsas))
    width = 0.25
    offsets = [-width, 0, width]
    
    colors_startup = ['#4A90E2', '#FF8C42', '#50C878']  # Blue, Orange, Green for startup
    colors_reg = ['#2E5C8A', '#C46A2E', '#3A8F5A']      # Darker shades for registration
    
    kem_labels = {'p256': 'P-256', 'mlkem512': 'ML-KEM-512', 'hqc128': 'HQC-128'}
    dsa_labels = {
        'ED25519': 'ECDSA',
        'MLDSA44': 'ML-DSA',
        'falcon512': 'FN-DSA',
        'CROSSrsdp128balanced': 'CROSS',
        'sphincssha2128fsimple': 'SLH-DSA(f)',
        'sphincssha2128ssimple': 'SLH-DSA(s)'
    }
    
    # Plot bars for each KEM - plot all startups first, then all registrations
    # This ensures legend groups them properly (all startups, then all registrations)
    startup_bars = []
    reg_bars = []
    
    for i, kem in enumerate(kems):
        startup_means = []
        startup_stds = []
        reg_means = []
        reg_stds = []
        
        for dsa in dsas:
            row = df[(df['kem'] == kem) & (df['dsa'] == dsa)]
            if not row.empty:
                startup_means.append(row['startup_mean'].values[0])
                startup_stds.append(row['startup_std'].values[0])
                reg_means.append(row['reg_mean'].values[0])
                reg_stds.append(row['reg_std'].values[0])
            else:
                startup_means.append(0)
                startup_stds.append(0)
                reg_means.append(0)
                reg_stds.append(0)
        
        # Plot stacked bars
        # Bottom part: startup (with error bar at top of startup segment)
        bar_startup = ax.bar(x + offsets[i], startup_means, width, 
                             label=f'{kem_labels.get(kem, kem)} (Startup)', 
                             color=colors_startup[i], alpha=0.9)
        startup_bars.append(bar_startup)
        
        # Error bars for startup segment (at top of startup bar)
        ax.errorbar(x + offsets[i], startup_means, yerr=startup_stds,
                   fmt='none', ecolor='black', capsize=3, capthick=1.5, 
                   linewidth=1.5, alpha=0.7)
        
        # Top part: registration (stacked on startup)
        bar_reg = ax.bar(x + offsets[i], reg_means, width, 
                         bottom=startup_means,
                         label=f'{kem_labels.get(kem, kem)} (Registration)', 
                         color=colors_reg[i], alpha=0.9)
        reg_bars.append(bar_reg)
        
        # Error bars for registration segment (at top of stacked bar)
        total_heights = [s + r for s, r in zip(startup_means, reg_means)]
        ax.errorbar(x + offsets[i], total_heights, yerr=reg_stds,
                   fmt='none', ecolor='black', capsize=3, capthick=1.5, 
                   linewidth=1.5, alpha=0.7)
    
    # Create custom legend order: all startups first, then all registrations
    handles, labels = ax.get_legend_handles_labels()
    # Current order is: startup[0], reg[0], startup[1], reg[1], startup[2], reg[2]
    # We want: startup[0], startup[1], startup[2], reg[0], reg[1], reg[2]
    startup_handles = [handles[0], handles[2], handles[4]]  # Extract startups
    reg_handles = [handles[1], handles[3], handles[5]]      # Extract registrations
    ordered_handles = startup_handles + reg_handles
    startup_labels = [labels[0], labels[2], labels[4]]
    reg_labels = [labels[1], labels[3], labels[5]]
    ordered_labels = startup_labels + reg_labels
    
    # Customize plot
    ax.set_xlabel('Digital Signature Algorithm (DSA)', fontsize=21)
    ax.set_ylabel('Total CPU Time (seconds)', fontsize=21)
    ax.set_title('CPU Utilization: Startup and Registration', fontsize=21, fontweight='bold')
    ax.set_xticks(x)
    ax.set_xticklabels([dsa_labels.get(dsa, dsa) for dsa in dsas], fontsize=18)
    ax.tick_params(axis='y', labelsize=18)
    ax.legend(ordered_handles, ordered_labels, fontsize=15, loc='upper left', ncol=2)
    ax.grid(axis='y', alpha=0.3, linestyle='--')
    
    plt.tight_layout()
    return fig

def main():
    results_dir = sys.argv[1] if len(sys.argv) > 1 else '2_cpu_results'
    summary_file = os.path.join(results_dir, 'summary_total.csv')
    output_file = os.path.join(results_dir, 'cpu_comparison_stacked.png')
    
    print(f"Loading CPU summary data from {summary_file}...")
    df = load_cpu_summary(summary_file)
    
    # Define order of DSAs and KEMs
    dsas = ['ED25519', 'MLDSA44', 'falcon512', 'CROSSrsdp128balanced', 
            'sphincssha2128fsimple', 'sphincssha2128ssimple']
    kems = ['p256', 'mlkem512', 'hqc128']
    
    # Print data overview
    print("\nAvailable combinations:")
    for _, row in df.iterrows():
        print(f"  {row['kem']:10s} + {row['dsa']:30s}: "
              f"Startup={row['startup_mean']:.3f}s, Reg={row['reg_mean']:.3f}s, "
              f"Total={row['total_mean']:.3f}s")
    
    # Generate plot
    print("\nGenerating stacked CPU utilization plot...")
    fig = plot_cpu_stacked(df, dsas, kems)
    
    fig.savefig(output_file, dpi=300, bbox_inches='tight')
    print(f"\nSaved: {output_file}")
    
    plt.show()

if __name__ == '__main__':
    main()
