#!/usr/bin/env python3
"""
Analyze PQC performance measurement results.
Computes statistics and generates summary tables.
"""

import csv
import math
import sys
from collections import defaultdict

def compute_stats(values):
    """Compute mean and standard deviation."""
    if not values:
        return 'N/A', 'N/A'
    
    n = len(values)
    mean = sum(values) / n
    variance = sum((x - mean) ** 2 for x in values) / n
    stddev = math.sqrt(variance)
    
    return mean, stddev

def main():
    master_csv = "results/all_measurements.csv"
    summary_csv = "results/summary_statistics.csv"
    
    # Read all measurements
    data = defaultdict(lambda: {'startup': [], 'uereg': []})
    
    try:
        with open(master_csv, 'r') as f:
            reader = csv.DictReader(f)
            for row in reader:
                key = (row['kem'], row['dsa'])
                
                if row['startup_time'] != 'N/A':
                    data[key]['startup'].append(float(row['startup_time']))
                
                if row['ue_reg_time'] != 'N/A':
                    # Convert from nanoseconds to seconds if needed
                    ue_reg = float(row['ue_reg_time'])
                    # If value is very large, it's in nanoseconds, convert to seconds
                    if ue_reg > 100:  # Assume values > 100 are in nanoseconds
                        ue_reg = ue_reg / 1e9
                    data[key]['uereg'].append(ue_reg)
    
    except FileNotFoundError:
        print(f"Error: {master_csv} not found. Run measurement script first.")
        sys.exit(1)
    
    # Compute statistics and write summary
    with open(summary_csv, 'w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(['kem', 'dsa', 'startup_mean', 'startup_std', 'uereg_mean', 'uereg_std'])
        
        for (kem, dsa), values in sorted(data.items()):
            startup_mean, startup_std = compute_stats(values['startup'])
            uereg_mean, uereg_std = compute_stats(values['uereg'])
            
            writer.writerow([
                kem, dsa,
                f"{startup_mean:.4f}" if startup_mean != 'N/A' else 'N/A',
                f"{startup_std:.4f}" if startup_std != 'N/A' else 'N/A',
                f"{uereg_mean:.6f}" if uereg_mean != 'N/A' else 'N/A',
                f"{uereg_std:.6f}" if uereg_std != 'N/A' else 'N/A'
            ])
    
    print("========================================")
    print("PQC Performance Analysis Summary")
    print("========================================")
    print("")
    
    # Print formatted table
    print(f"{'KEM':<12} {'DSA':<25} {'Startup (s)':<20} {'UE Reg (s)':<20}")
    print("-" * 77)
    
    for (kem, dsa), values in sorted(data.items()):
        startup_mean, startup_std = compute_stats(values['startup'])
        uereg_mean, uereg_std = compute_stats(values['uereg'])
        
        startup_str = f"{startup_mean:.4f} ± {startup_std:.4f}" if startup_mean != 'N/A' else 'N/A'
        uereg_str = f"{uereg_mean:.6f} ± {uereg_std:.6f}" if uereg_mean != 'N/A' else 'N/A'
        
        print(f"{kem:<12} {dsa:<25} {startup_str:<20} {uereg_str:<20}")
    
    print("")
    print("========================================")
    print(f"Summary saved to: {summary_csv}")
    print("========================================")

if __name__ == '__main__':
    main()
