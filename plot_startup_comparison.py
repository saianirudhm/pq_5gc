#!/usr/bin/env python3
"""
Plot startup time comparison for sequential vs rolling restarts.
Creates separate bar plots for each restart type with error bars.
"""

import csv
import matplotlib.pyplot as plt
import numpy as np
from collections import defaultdict

def load_and_process_data(csv_file):
    """Load raw measurements and compute mean/std for each combination."""
    data = defaultdict(lambda: defaultdict(lambda: defaultdict(list)))
    
    with open(csv_file, 'r') as f:
        reader = csv.DictReader(f)
        for row in reader:
            kem = row['kem']
            dsa = row['dsa']
            restart_type = row['restart_type']
            startup_time = row['startup_time']
            
            # Skip N/A values
            if startup_time != 'N/A':
                data[restart_type][dsa][kem].append(float(startup_time))
    
    # Compute statistics
    stats = defaultdict(lambda: defaultdict(lambda: defaultdict(dict)))
    for restart_type in data:
        for dsa in data[restart_type]:
            for kem in data[restart_type][dsa]:
                values = data[restart_type][dsa][kem]
                stats[restart_type][dsa][kem]['mean'] = np.mean(values)
                stats[restart_type][dsa][kem]['std'] = np.std(values)
                stats[restart_type][dsa][kem]['count'] = len(values)
    
    return stats

def plot_restart_comparison(stats, restart_type, dsas, kems, ylabel='Startup Time (s)', title=''):
    """Create grouped bar plot with error bars for one restart type."""
    
    fig, ax = plt.subplots(figsize=(12, 6))
    
    # Set up bar positions
    x = np.arange(len(dsas))
    width = 0.25
    offsets = [-width, 0, width]
    
    colors = ['#1f77b4', '#ff7f0e', '#2ca02c']  # Blue, Orange, Green
    kem_labels = {'p256': 'P-256 (Classical)', 'mlkem512': 'ML-KEM-512', 'hqc128': 'HQC-128'}
    
    # Plot bars for each KEM
    for i, kem in enumerate(kems):
        means = []
        stds = []
        
        for dsa in dsas:
            if kem in stats[restart_type][dsa]:
                means.append(stats[restart_type][dsa][kem]['mean'])
                stds.append(stats[restart_type][dsa][kem]['std'])
            else:
                means.append(0)
                stds.append(0)
        
        ax.bar(x + offsets[i], means, width, yerr=stds, 
               label=kem_labels[kem], color=colors[i], alpha=0.8, 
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

def save_summary_stats(stats, dsas, kems, output_file):
    """Save computed statistics to CSV."""
    with open(output_file, 'w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(['restart_type', 'kem', 'dsa', 'mean_startup_time', 'std_startup_time', 'count'])
        
        for restart_type in ['sequential', 'rolling']:
            for dsa in dsas:
                for kem in kems:
                    if kem in stats[restart_type][dsa]:
                        mean = stats[restart_type][dsa][kem]['mean']
                        std = stats[restart_type][dsa][kem]['std']
                        count = stats[restart_type][dsa][kem]['count']
                        writer.writerow([restart_type, kem, dsa, f'{mean:.6f}', f'{std:.6f}', count])

def main():
    input_csv = "results/all_startup_measurements.csv"
    summary_csv = "results/startup_summary_statistics.csv"
    
    # Load and process data
    print("Loading startup measurements...")
    stats = load_and_process_data(input_csv)
    
    # Define order of DSAs and KEMs
    dsas = ['ED25519', 'MLDSA44', 'falcon512', 'CROSSrsdp128balanced']
    kems = ['p256', 'mlkem512', 'hqc128']
    
    # Save summary statistics
    print("Saving summary statistics...")
    save_summary_stats(stats, dsas, kems, summary_csv)
    print(f"Saved: {summary_csv}")
    
    # Plot Sequential Restart Times
    print("Generating Sequential Restart plot...")
    fig1 = plot_restart_comparison(
        stats, 'sequential', dsas, kems,
        ylabel='Startup Time (seconds)',
        title='5G Core Startup Time - Sequential Restart'
    )
    fig1.savefig('results/startup_sequential_comparison.png', dpi=300, bbox_inches='tight')
    print("Saved: results/startup_sequential_comparison.png")
    
    # Plot Rolling Restart Times
    print("Generating Rolling Restart plot...")
    fig2 = plot_restart_comparison(
        stats, 'rolling', dsas, kems,
        ylabel='Startup Time (seconds)',
        title='5G Core Startup Time - Rolling Restart'
    )
    fig2.savefig('results/startup_rolling_comparison.png', dpi=300, bbox_inches='tight')
    print("Saved: results/startup_rolling_comparison.png")
    
    # Print some statistics
    print("\n" + "="*60)
    print("Summary Statistics")
    print("="*60)
    for restart_type in ['sequential', 'rolling']:
        print(f"\n{restart_type.upper()} RESTART:")
        for dsa in dsas:
            print(f"\n  {dsa}:")
            for kem in kems:
                if kem in stats[restart_type][dsa]:
                    mean = stats[restart_type][dsa][kem]['mean']
                    std = stats[restart_type][dsa][kem]['std']
                    count = stats[restart_type][dsa][kem]['count']
                    print(f"    {kem:12s}: {mean:8.4f} ± {std:6.4f} s  (n={count})")
    
    print("\nPlot generation complete!")
    plt.show()

if __name__ == '__main__':
    main()
