#!/usr/bin/env python3
"""
Compare HQC256 performance between MTU 1500 and MTU 65535.
Computes averages and creates a comparison plot.
"""

import csv
import matplotlib.pyplot as plt
import numpy as np

def load_and_process_csv(filename, mtu_label):
    """Load CSV and compute averages, excluding header issues."""
    startup_times = []
    uereg_times = []
    
    with open(filename, 'r') as f:
        reader = csv.DictReader(f)
        for row in reader:
            try:
                startup = float(row['startup_time'])
                uereg = float(row['ue_reg_time'])
                startup_times.append(startup)
                uereg_times.append(uereg)
            except (ValueError, KeyError):
                continue  # Skip invalid rows
    
    # Compute averages
    startup_avg = np.mean(startup_times)
    startup_std = np.std(startup_times)
    uereg_avg = np.mean(uereg_times)
    uereg_std = np.std(uereg_times)
    
    print(f"\n{mtu_label} Results:")
    print(f"  Core Startup: {startup_avg:.3f} ± {startup_std:.3f} s")
    print(f"  UE Registration: {uereg_avg:.3f} ± {uereg_std:.3f} s")
    print(f"  Sample size: {len(startup_times)} measurements")
    
    return {
        'mtu': mtu_label,
        'startup_avg': startup_avg,
        'startup_std': startup_std,
        'uereg_avg': uereg_avg,
        'uereg_std': uereg_std,
        'count': len(startup_times)
    }

def create_comparison_plot(results_1500, results_65535):
    """Create a comparison plot for both metrics."""
    
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(14, 6))
    
    # Data for plotting
    mtu_labels = ['MTU 1500', 'MTU 65535']
    startup_means = [results_1500['startup_avg'], results_65535['startup_avg']]
    startup_stds = [results_1500['startup_std'], results_65535['startup_std']]
    uereg_means = [results_1500['uereg_avg'], results_65535['uereg_avg']]
    uereg_stds = [results_1500['uereg_std'], results_65535['uereg_std']]
    
    # Colors
    colors = ['#FF6B6B', '#4ECDC4']
    
    # Plot 1: Core Startup Time
    bars1 = ax1.bar(mtu_labels, startup_means, yerr=startup_stds, 
                   color=colors, alpha=0.8, capsize=10, 
                   error_kw={'linewidth': 2, 'ecolor': 'black'})
    
    ax1.set_ylabel('Core Startup Time (seconds)', fontsize=12, fontweight='bold')
    ax1.set_title('HQC-256 Core Startup Time\nMTU Comparison', fontsize=14, fontweight='bold')
    ax1.grid(axis='y', alpha=0.3, linestyle='--')
    
    # Add value labels on bars
    for bar, mean, std in zip(bars1, startup_means, startup_stds):
        height = bar.get_height()
        ax1.text(bar.get_x() + bar.get_width()/2., height + std/2,
                f'{mean:.2f}s', ha='center', va='bottom', fontweight='bold')
    
    # Plot 2: UE Registration Time  
    bars2 = ax2.bar(mtu_labels, uereg_means, yerr=uereg_stds,
                   color=colors, alpha=0.8, capsize=10,
                   error_kw={'linewidth': 2, 'ecolor': 'black'})
    
    ax2.set_ylabel('UE Registration Time (seconds)', fontsize=12, fontweight='bold')
    ax2.set_title('HQC-256 UE Registration Time\nMTU Comparison', fontsize=14, fontweight='bold')
    ax2.grid(axis='y', alpha=0.3, linestyle='--')
    
    # Add value labels on bars
    for bar, mean, std in zip(bars2, uereg_means, uereg_stds):
        height = bar.get_height()
        ax2.text(bar.get_x() + bar.get_width()/2., height + std/2,
                f'{mean:.2f}s', ha='center', va='bottom', fontweight='bold')
    
    plt.tight_layout()
    
    # Save the plot
    plt.savefig('results/hqc256_mtu_comparison.png', dpi=300, bbox_inches='tight')
    print(f"\nPlot saved as: results/hqc256_mtu_comparison.png")
    
    return fig

def compute_differences(results_1500, results_65535):
    """Compute and display performance differences."""
    
    startup_diff = ((results_65535['startup_avg'] - results_1500['startup_avg']) / results_1500['startup_avg']) * 100
    uereg_diff = ((results_65535['uereg_avg'] - results_1500['uereg_avg']) / results_1500['uereg_avg']) * 100
    
    print(f"\n" + "="*60)
    print("PERFORMANCE DIFFERENCE (MTU 65535 vs MTU 1500)")
    print("="*60)
    print(f"Core Startup Time:")
    print(f"  MTU 1500:  {results_1500['startup_avg']:.3f} ± {results_1500['startup_std']:.3f} s")
    print(f"  MTU 65535: {results_65535['startup_avg']:.3f} ± {results_65535['startup_std']:.3f} s")
    print(f"  Difference: {startup_diff:+.2f}% ({'faster' if startup_diff < 0 else 'slower'} with jumbo frames)")
    
    print(f"\nUE Registration Time:")
    print(f"  MTU 1500:  {results_1500['uereg_avg']:.3f} ± {results_1500['uereg_std']:.3f} s")
    print(f"  MTU 65535: {results_65535['uereg_avg']:.3f} ± {results_65535['uereg_std']:.3f} s")  
    print(f"  Difference: {uereg_diff:+.2f}% ({'faster' if uereg_diff < 0 else 'slower'} with jumbo frames)")
    
    print(f"\nStatistical Significance:")
    print(f"  Startup difference: {abs(results_65535['startup_avg'] - results_1500['startup_avg']):.3f}s")
    print(f"  Combined std dev: {np.sqrt(results_1500['startup_std']**2 + results_65535['startup_std']**2):.3f}s")
    print(f"  UE reg difference: {abs(results_65535['uereg_avg'] - results_1500['uereg_avg']):.3f}s")
    print(f"  Combined std dev: {np.sqrt(results_1500['uereg_std']**2 + results_65535['uereg_std']**2):.3f}s")

def main():
    print("="*60)
    print("HQC-256 MTU Comparison Analysis")
    print("="*60)
    
    # Load and process both datasets
    results_1500 = load_and_process_csv('results/hqc256_CROSS_1500.csv', 'MTU 1500')
    results_65535 = load_and_process_csv('results/hqc256_CROSS_inf.csv', 'MTU 65535')
    
    # Create comparison plot
    fig = create_comparison_plot(results_1500, results_65535)
    
    # Compute and display differences
    compute_differences(results_1500, results_65535)
    
    print(f"\nAnalysis complete!")
    plt.show()

if __name__ == '__main__':
    main()