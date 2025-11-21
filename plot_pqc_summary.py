#!/usr/bin/env python3
"""
Plot PQC performance summary statistics.
Creates bar plots with error bars showing mean ± stddev for each KEM+DSA combination.
"""

import csv
import matplotlib
import matplotlib.pyplot as plt
import numpy as np
from collections import defaultdict

# Use Type 42 (TrueType) fonts for publication-quality outputs
matplotlib.rcParams['pdf.fonttype'] = 42
matplotlib.rcParams['ps.fonttype'] = 42

def load_summary_stats(csv_file):
    """Load summary statistics from CSV."""
    data = defaultdict(lambda: defaultdict(dict))
    
    with open(csv_file, 'r') as f:
        reader = csv.DictReader(f)
        for row in reader:
            kem = row['kem']
            dsa = row['dsa']
            
            data[dsa][kem]['startup_mean'] = float(row['startup_mean']) if row['startup_mean'] != 'N/A' else 0
            data[dsa][kem]['startup_std'] = float(row['startup_std']) if row['startup_std'] != 'N/A' else 0
            data[dsa][kem]['uereg_mean'] = float(row['uereg_mean']) if row['uereg_mean'] != 'N/A' else 0
            data[dsa][kem]['uereg_std'] = float(row['uereg_std']) if row['uereg_std'] != 'N/A' else 0
    
    return data

def plot_comparison(data, dsas, kems, metric='startup', ylabel='Time (s)', title=''):
    """Create grouped bar plot with error bars."""
    
    fig, ax = plt.subplots(figsize=(12, 6))
    
    # Set up bar positions
    x = np.arange(len(dsas))
    width = 0.25
    offsets = [-width, 0, width]
    
    colors = ['#1f77b4', '#ff7f0e', '#2ca02c']  # Blue, Orange, Green
    
    # Plot bars for each KEM
    for i, kem in enumerate(kems):
        means = []
        stds = []
        
        for dsa in dsas:
            if kem in data[dsa]:
                means.append(data[dsa][kem][f'{metric}_mean'])
                stds.append(data[dsa][kem][f'{metric}_std'])
            else:
                means.append(0)
                stds.append(0)
        
        ax.bar(x + offsets[i], means, width, yerr=stds, 
               label=kem, color=colors[i], alpha=0.8, 
               capsize=5, error_kw={'linewidth': 1.5})
    
    # Customize plot
    ax.set_xlabel('Digital Signature Algorithm (DSA)', fontsize=12, fontweight='bold')
    ax.set_ylabel(ylabel, fontsize=12, fontweight='bold')
    ax.set_title(title, fontsize=14, fontweight='bold')
    ax.set_xticks(x)
    ax.set_xticklabels(dsas, fontsize=10)
    ax.legend(title='KEM Algorithm', fontsize=10, title_fontsize=11)
    ax.grid(axis='y', alpha=0.3, linestyle='--')
    
    plt.tight_layout()
    return fig

def main():
    summary_csv = "results/summary_statistics.csv"
    
    # Load data
    print("Loading summary statistics...")
    data = load_summary_stats(summary_csv)
    
    # Define order of DSAs and KEMs
    dsas = ['ED25519', 'MLDSA44', 'falcon512', 'CROSSrsdp128balanced', 'sphincssha2128fsimple', 'sphincssha2128ssimple']
    kems = ['p256', 'mlkem512', 'hqc128']
    
    # Plot Core Startup Time
    print("Generating Core Startup Time plot...")
    fig1 = plot_comparison(
        data, dsas, kems,
        metric='startup',
        ylabel='Core Startup Time (s)',
        title='5G Core Network Startup Time by PQC Combination'
    )
    fig1.savefig('results/pqc_startup_comparison.png', dpi=300, bbox_inches='tight')
    print("Saved: results/pqc_startup_comparison.png")
    
    # Plot UE Registration Time
    print("Generating UE Registration Time plot...")
    fig2 = plot_comparison(
        data, dsas, kems,
        metric='uereg',
        ylabel='UE Registration Time (s)',
        title='UE Registration Time by PQC Combination'
    )
    fig2.savefig('results/pqc_uereg_comparison.png', dpi=300, bbox_inches='tight')
    print("Saved: results/pqc_uereg_comparison.png")
    
    print("\nPlot generation complete!")
    plt.show()

if __name__ == '__main__':
    main()
