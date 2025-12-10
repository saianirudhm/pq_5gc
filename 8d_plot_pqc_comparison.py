#!/usr/bin/env python3
"""
Plot PQC performance from CSV directory.
Creates 4 plots: SCP startup, SCP reg time, NRF startup, NRF reg time.
Each plot shows bar graphs with error bars for all KEM+DSA combinations.

Usage: ./8d_plot_pqc_comparison.py [directory]
       Default directory: 8_captures
"""

import os
import sys
import csv
import glob
import matplotlib
import matplotlib.pyplot as plt
import numpy as np
from collections import defaultdict

# Use Type 42 (TrueType) fonts for publication-quality outputs
matplotlib.rcParams['pdf.fonttype'] = 42
matplotlib.rcParams['ps.fonttype'] = 42

def parse_csv_files(directory):
    """Parse all CSV files in directory and extract statistics."""
    data = defaultdict(lambda: defaultdict(lambda: {'startup_mean': 0, 'startup_std': 0, 
                                                      'uereg_mean': 0, 'uereg_std': 0}))
    
    csv_files = glob.glob(os.path.join(directory, "*.csv"))
    
    for csv_file in csv_files:
        # Extract KEM, DSA, and mode from filename (e.g., hqc128_ED25519_scp.csv)
        basename = os.path.basename(csv_file)
        parts = basename.replace('.csv', '').split('_')
        
        # Expected format: {kem}_{dsa}_{mode}.csv
        if len(parts) >= 3:
            kem = parts[0]
            dsa = parts[1]
            mode = parts[2]  # 'scp' or 'nrf'
            
            # Read CSV and calculate statistics
            startup_times = []
            uereg_times = []
            
            try:
                with open(csv_file, 'r') as f:
                    reader = csv.DictReader(f)
                    for row in reader:
                        try:
                            startup_times.append(float(row['startup_time']))
                            uereg_times.append(float(row['ue_reg_time']))
                        except (ValueError, KeyError):
                            pass
                
                if startup_times and uereg_times:
                    # Calculate means and standard deviations
                    startup_mean = sum(startup_times) / len(startup_times)
                    startup_var = sum((x - startup_mean)**2 for x in startup_times) / len(startup_times)
                    startup_std = startup_var ** 0.5
                    
                    uereg_mean = sum(uereg_times) / len(uereg_times)
                    uereg_var = sum((x - uereg_mean)**2 for x in uereg_times) / len(uereg_times)
                    uereg_std = uereg_var ** 0.5
                    
                    data[mode][(kem, dsa)] = {
                        'startup_mean': startup_mean,
                        'startup_std': startup_std,
                        'uereg_mean': uereg_mean,
                        'uereg_std': uereg_std
                    }
            except Exception as e:
                print(f"Error processing {csv_file}: {e}")
    
    return data

def plot_metric_by_mode(data, mode, metric, ylabel, title):
    """Create bar plot for a specific mode and metric."""
    
    fig, ax = plt.subplots(figsize=(14, 7))
    
    # Get all combinations for this mode
    combinations = sorted(data[mode].keys())
    
    if not combinations:
        print(f"No data for mode: {mode}")
        return fig
    
    # Extract KEMs and DSAs
    kems_set = set(kem for kem, dsa in combinations)
    dsas_set = set(dsa for kem, dsa in combinations)
    
    # Define KEM and DSA order
    kem_order = ['p256', 'mlkem512', 'hqc128']
    kems = [kem for kem in kem_order if kem in kems_set]
    
    dsa_order = ['ED25519', 'MLDSA44', 'falcon512', 'CROSSrsdp128balanced', 'sphincssha2128fsimple', 'sphincssha2128ssimple']
    dsas = [dsa for dsa in dsa_order if dsa in dsas_set]
    
    # Label mappings - match 2e_plot_cpu_summary.py exactly
    kem_labels = {'p256': 'P-256', 'mlkem512': 'ML-KEM-512', 'hqc128': 'HQC-128'}
    dsa_labels = {
        'ED25519': 'ECDSA',
        'MLDSA44': 'ML-DSA',
        'falcon512': 'FN-DSA',
        'CROSSrsdp128balanced': 'CROSS',
        'sphincssha2128fsimple': 'SLH-DSA(f)',
        'sphincssha2128ssimple': 'SLH-DSA(s)'
    }
    
    # Set up bar positions
    x = np.arange(len(dsas))
    width = 0.25
    offsets = [-width, 0, width]
    
    # Map colors to KEMs: p256=blue, mlkem512=orange, hqc128=green
    color_map = {'p256': '#1f77b4', 'mlkem512': '#ff7f0e', 'hqc128': '#2ca02c'}
    colors = [color_map[kem] for kem in kems]
    
    # Plot bars for each KEM
    for i, kem in enumerate(kems):
        means = []
        stds = []
        
        for dsa in dsas:
            if (kem, dsa) in data[mode]:
                means.append(data[mode][(kem, dsa)][f'{metric}_mean'])
                stds.append(data[mode][(kem, dsa)][f'{metric}_std'])
            else:
                means.append(0)
                stds.append(0)
        
        ax.bar(x + offsets[i], means, width, yerr=stds,
               label=kem_labels.get(kem, kem), color=colors[i], alpha=0.9,
               capsize=3, error_kw={'linewidth': 1.5})
    
    # Customize plot - match 2e_plot_cpu_summary.py exactly
    ax.set_xlabel('Digital Signature Algorithm (DSA)', fontsize=21)
    ax.set_ylabel(ylabel, fontsize=21)
    ax.set_title(title, fontsize=21, fontweight='bold')
    ax.set_xticks(x)
    ax.set_xticklabels([dsa_labels.get(dsa, dsa) for dsa in dsas], fontsize=18)
    ax.tick_params(axis='y', labelsize=18)
    
    # Set custom y-axis ticks for NRF startup case
    if mode == 'nrf' and metric == 'startup':
        ax.set_yticks([0.0, 0.5, 1.0, 1.5, 2.0])
    
    ax.legend(fontsize=15, loc='upper left')
    ax.grid(axis='y', alpha=0.3, linestyle='--')
    
    # Add horizontal reference line based on mode and metric
    if metric == 'uereg':
        # 0.25s for UE registration (both SCP and NRF)
        ax.axhline(y=0.25, color='red', linestyle='--', linewidth=2, alpha=0.7, label='No-TLS (0.25s)')
    elif metric == 'startup':
        if mode == 'nrf':
            # 0.37s for NRF startup
            ax.axhline(y=0.37, color='red', linestyle='--', linewidth=2, alpha=0.7, label='No-TLS (0.37s)')
        elif mode == 'scp':
            # 0.42s for SCP startup
            ax.axhline(y=0.42, color='red', linestyle='--', linewidth=2, alpha=0.7, label='No-TLS (0.42s)')
    
    # Update legend to include reference line if it was added
    ax.legend(fontsize=15, loc='upper left')
    
    plt.tight_layout()
    return fig

def main():
    # Get directory from command line argument or use default
    results_dir = sys.argv[1] if len(sys.argv) > 1 else "8_captures"
    
    if not os.path.exists(results_dir):
        print(f"Error: Directory {results_dir} not found")
        return
    
    print(f"[+] Parsing CSV files from {results_dir}...")
    data = parse_csv_files(results_dir)
    
    if not data:
        print("No valid data found")
        return
    
    print(f"[+] Found data for modes: {list(data.keys())}")
    
    # Create 4 plots
    plots = [
        ('scp', 'startup', 'Core Startup Time (s)', 'SCP: Core Startup Time by PQC Combination'),
        ('scp', 'uereg', 'UE Registration Time (s)', 'SCP: UE Registration Time by PQC Combination'),
        ('nrf', 'startup', 'Core Startup Time (s)', 'NRF: Core Startup Time by PQC Combination'),
        ('nrf', 'uereg', 'UE Registration Time (s)', 'NRF: UE Registration Time by PQC Combination'),
    ]
    
    for mode, metric, ylabel, title in plots:
        if mode in data:
            print(f"[+] Generating plot: {title}")
            fig = plot_metric_by_mode(data, mode, metric, ylabel, title)
            
            # Save plot to 8_captures directory
            filename = os.path.join(results_dir, f"pqc_{mode}_{metric}_comparison.png")
            fig.savefig(filename, dpi=300, bbox_inches='tight')
            print(f"    Saved: {filename}")
        else:
            print(f"[!] No data for mode: {mode}")
    
    print("\n[+] Plot generation complete!")

if __name__ == '__main__':
    main()
