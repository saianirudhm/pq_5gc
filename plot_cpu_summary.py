#!/usr/bin/env python3
"""
Plot CPU utilization summary for all PQC combinations.
Creates grouped bar plot showing total CPU-seconds consumed.
"""

import csv
import matplotlib.pyplot as plt
import numpy as np
import glob
from collections import defaultdict

def load_cpu_summaries(results_dir='cpu_results'):
    """Load all summary CSV files and calculate statistics."""
    data = defaultdict(lambda: defaultdict(dict))
    
    # Find all summary files
    summary_files = glob.glob(f'{results_dir}/*_summary.csv')
    
    for filepath in summary_files:
        # Extract KEM and DSA from filename
        # Format: cpu_results/{kem}_{dsa}_summary.csv
        filename = filepath.replace(f'{results_dir}/', '').replace('_summary.csv', '')
        parts = filename.split('_')
        
        # Handle DSAs with underscores (e.g., sphincssha2128fsimple)
        # Last part is always DSA, everything before is KEM
        dsa = parts[-1]
        kem = '_'.join(parts[:-1])
        
        # Read iteration data
        cpu_times = []
        with open(filepath, 'r') as f:
            reader = csv.DictReader(f)
            for row in reader:
                cpu_times.append(float(row['total_cpu_sec']))
        
        # Calculate statistics
        if cpu_times:
            data[dsa][kem]['mean'] = np.mean(cpu_times)
            data[dsa][kem]['std'] = np.std(cpu_times)
        else:
            data[dsa][kem]['mean'] = 0
            data[dsa][kem]['std'] = 0
    
    return data

def plot_cpu_comparison(data, dsas, kems):
    """Create grouped bar plot with error bars for CPU utilization."""
    
    fig, ax = plt.subplots(figsize=(14, 7))
    
    # Set up bar positions
    x = np.arange(len(dsas))
    width = 0.25
    offsets = [-width, 0, width]
    
    colors = ['#1f77b4', '#ff7f0e', '#2ca02c']  # Blue, Orange, Green
    labels = {'p256': 'P-256', 'mlkem512': 'ML-KEM-512', 'hqc128': 'HQC-128'}
    
    # Plot bars for each KEM
    for i, kem in enumerate(kems):
        means = []
        stds = []
        
        for dsa in dsas:
            if kem in data[dsa]:
                means.append(data[dsa][kem]['mean'])
                stds.append(data[dsa][kem]['std'])
            else:
                means.append(0)
                stds.append(0)
        
        ax.bar(x + offsets[i], means, width, yerr=stds, 
               label=labels.get(kem, kem), color=colors[i], alpha=0.8, 
               capsize=5, error_kw={'linewidth': 1.5})
    
    # Customize plot
    ax.set_xlabel('Digital Signature Algorithm (DSA)', fontsize=12, fontweight='bold')
    ax.set_ylabel('Total CPU Time (seconds)', fontsize=12, fontweight='bold')
    ax.set_title('CPU Utilization for 5G Core Startup + UE Registration', fontsize=14, fontweight='bold')
    ax.set_xticks(x)
    ax.set_xticklabels(dsas, fontsize=10)
    ax.legend(title='KEM Algorithm', fontsize=10, title_fontsize=11, loc='upper left')
    ax.grid(axis='y', alpha=0.3, linestyle='--')
    
    plt.tight_layout()
    return fig

def main():
    print("Loading CPU summary data...")
    data = load_cpu_summaries('cpu_results')
    
    # Define order of DSAs and KEMs
    dsas = ['ED25519', 'MLDSA44', 'falcon512', 'CROSSrsdp128balanced', 
            'sphincssha2128fsimple', 'sphincssha2128ssimple']
    kems = ['p256', 'mlkem512', 'hqc128']
    
    # Check what data we have
    print("\nAvailable combinations:")
    for dsa in dsas:
        for kem in kems:
            if kem in data[dsa]:
                mean = data[dsa][kem]['mean']
                std = data[dsa][kem]['std']
                print(f"  {kem:10s} + {dsa:25s}: {mean:.3f} ± {std:.3f} s")
    
    # Generate plot
    print("\nGenerating CPU utilization comparison plot...")
    fig = plot_cpu_comparison(data, dsas, kems)
    
    output_file = 'cpu_results/cpu_comparison.png'
    fig.savefig(output_file, dpi=300, bbox_inches='tight')
    print(f"\nSaved: {output_file}")
    
    plt.show()

if __name__ == '__main__':
    main()
