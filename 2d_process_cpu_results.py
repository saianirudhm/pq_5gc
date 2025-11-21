#!/usr/bin/env python3
"""
Process CPU measurement results and generate summary statistics.
Reads per-NF, per-iteration data and generates:
1. Per-NF summary (mean, stddev) for each PQC combo
2. Total summary (sum across all NFs) for each PQC combo
"""

import pandas as pd
import glob
import numpy as np
import os
import sys

def process_results(results_dir='2_cpu_results'):
    """Process all iteration CSVs and generate summaries."""
    
    # Find all iteration files
    iteration_files = glob.glob(os.path.join(results_dir, '*_all_iterations.csv'))
    
    if not iteration_files:
        print("Error: No iteration files found in", results_dir)
        return
    
    print(f"Found {len(iteration_files)} PQC combination files")
    
    # Process each file and collect summaries
    per_nf_summaries = []
    total_summaries = []
    
    for filepath in sorted(iteration_files):
        # Extract KEM and DSA from filename
        filename = os.path.basename(filepath).replace('_all_iterations.csv', '')
        parts = filename.split('_')
        dsa = parts[-1]
        kem = '_'.join(parts[:-1])
        
        print(f"  Processing: {kem} + {dsa}")
        
        # Read the data
        df = pd.read_csv(filepath)
        
        # Per-NF statistics
        for nf in df['container'].unique():
            nf_data = df[df['container'] == nf]
            
            startup_mean = nf_data['startup_cpu_sec'].mean()
            startup_std = nf_data['startup_cpu_sec'].std()
            reg_mean = nf_data['reg_cpu_sec'].mean()
            reg_std = nf_data['reg_cpu_sec'].std()
            
            per_nf_summaries.append({
                'kem': kem,
                'dsa': dsa,
                'nf': nf,
                'startup_mean': startup_mean,
                'startup_std': startup_std,
                'reg_mean': reg_mean,
                'reg_std': reg_std,
                'total_mean': startup_mean + reg_mean,
                'total_std': np.sqrt(startup_std**2 + reg_std**2)  # Combined uncertainty
            })
        
        # Total across all NFs per iteration
        iter_totals = df.groupby('iteration').agg({
            'startup_cpu_sec': 'sum',
            'reg_cpu_sec': 'sum'
        }).reset_index()
        iter_totals['total_cpu_sec'] = iter_totals['startup_cpu_sec'] + iter_totals['reg_cpu_sec']
        
        total_summaries.append({
            'kem': kem,
            'dsa': dsa,
            'startup_mean': iter_totals['startup_cpu_sec'].mean(),
            'startup_std': iter_totals['startup_cpu_sec'].std(),
            'reg_mean': iter_totals['reg_cpu_sec'].mean(),
            'reg_std': iter_totals['reg_cpu_sec'].std(),
            'total_mean': iter_totals['total_cpu_sec'].mean(),
            'total_std': iter_totals['total_cpu_sec'].std()
        })
    
    # Create DataFrames
    per_nf_df = pd.DataFrame(per_nf_summaries)
    total_df = pd.DataFrame(total_summaries)
    
    # Sort by total CPU usage
    total_df = total_df.sort_values('total_mean')
    
    # Save summaries
    per_nf_file = os.path.join(results_dir, 'summary_per_nf.csv')
    total_file = os.path.join(results_dir, 'summary_total.csv')
    
    per_nf_df.to_csv(per_nf_file, index=False)
    total_df.to_csv(total_file, index=False)
    
    print(f"\n[+] Per-NF summary saved to: {per_nf_file}")
    print(f"[+] Total summary saved to: {total_file}")
    
    # Print total summary
    print("\n" + "="*80)
    print("CPU Utilization Summary (Total across all NFs)")
    print("="*80)
    print(f"{'KEM':<12} {'DSA':<30} {'Startup (s)':<15} {'Reg (s)':<15} {'Total (s)':<15}")
    print("-"*80)
    
    for _, row in total_df.iterrows():
        print(f"{row['kem']:<12} {row['dsa']:<30} "
              f"{row['startup_mean']:>6.3f}±{row['startup_std']:>5.3f}   "
              f"{row['reg_mean']:>6.3f}±{row['reg_std']:>5.3f}   "
              f"{row['total_mean']:>6.3f}±{row['total_std']:>5.3f}")
    
    print("="*80 + "\n")

if __name__ == '__main__':
    results_dir = sys.argv[1] if len(sys.argv) > 1 else '2_cpu_results'
    process_results(results_dir)
