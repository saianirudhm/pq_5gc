#!/usr/bin/env python3
"""
Simple analysis of HQC256 MTU comparison without external dependencies.
"""

import csv
import math

def load_and_analyze_csv(filename, label):
    """Load CSV and compute statistics."""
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
                continue
    
    # Compute statistics
    def compute_stats(values):
        n = len(values)
        if n == 0:
            return 0, 0
        mean = sum(values) / n
        variance = sum((x - mean) ** 2 for x in values) / (n - 1) if n > 1 else 0
        std = math.sqrt(variance)
        return mean, std
    
    startup_avg, startup_std = compute_stats(startup_times)
    uereg_avg, uereg_std = compute_stats(uereg_times)
    
    print(f"\n{label}:")
    print(f"  Core Startup:     {startup_avg:.3f} ± {startup_std:.3f} s  (n={len(startup_times)})")
    print(f"  UE Registration:  {uereg_avg:.3f} ± {uereg_std:.3f} s  (n={len(uereg_times)})")
    
    return {
        'label': label,
        'startup_avg': startup_avg,
        'startup_std': startup_std,
        'uereg_avg': uereg_avg,
        'uereg_std': uereg_std,
        'count': len(startup_times)
    }

def main():
    print("="*60)
    print("HQC-256 MTU Comparison Analysis")
    print("="*60)
    
    # Analyze both datasets
    results_1500 = load_and_analyze_csv('results/hqc256_CROSS_1500.csv', 'MTU 1500')
    results_65535 = load_and_analyze_csv('results/hqc256_CROSS_inf.csv', 'MTU 65535 (Jumbo)')
    
    # Compute differences
    startup_diff = results_65535['startup_avg'] - results_1500['startup_avg']
    startup_pct = (startup_diff / results_1500['startup_avg']) * 100
    
    uereg_diff = results_65535['uereg_avg'] - results_1500['uereg_avg']
    uereg_pct = (uereg_diff / results_1500['uereg_avg']) * 100
    
    print(f"\n" + "="*60)
    print("PERFORMANCE COMPARISON")
    print("="*60)
    
    print(f"Core Startup Time:")
    print(f"  MTU 1500:   {results_1500['startup_avg']:.3f}s")
    print(f"  MTU 65535:  {results_65535['startup_avg']:.3f}s")
    print(f"  Difference: {startup_diff:+.3f}s ({startup_pct:+.2f}%)")
    
    print(f"\nUE Registration Time:")
    print(f"  MTU 1500:   {results_1500['uereg_avg']:.3f}s")
    print(f"  MTU 65535:  {results_65535['uereg_avg']:.3f}s")
    print(f"  Difference: {uereg_diff:+.3f}s ({uereg_pct:+.2f}%)")
    
    # Statistical significance check
    startup_combined_std = math.sqrt(results_1500['startup_std']**2 + results_65535['startup_std']**2)
    uereg_combined_std = math.sqrt(results_1500['uereg_std']**2 + results_65535['uereg_std']**2)
    
    print(f"\nStatistical Significance:")
    print(f"  Startup difference ({abs(startup_diff):.3f}s) vs combined std ({startup_combined_std:.3f}s)")
    if abs(startup_diff) > startup_combined_std:
        print(f"    → Startup difference is SIGNIFICANT")
    else:
        print(f"    → Startup difference is within noise")
        
    print(f"  UE reg difference ({abs(uereg_diff):.3f}s) vs combined std ({uereg_combined_std:.3f}s)")
    if abs(uereg_diff) > uereg_combined_std:
        print(f"    → UE registration difference is SIGNIFICANT")
    else:
        print(f"    → UE registration difference is within noise")
    
    print(f"\n" + "="*60)
    print("CONCLUSION")
    print("="*60)
    if abs(startup_pct) < 5 and abs(uereg_pct) < 5:
        print("MTU change shows MINIMAL impact (<5%) on HQC-256 performance.")
        print("Network MTU is NOT the bottleneck for PQC operations.")
    else:
        print(f"MTU change shows measurable impact on HQC-256 performance.")
    
    # Create simple plot data for external plotting
    print(f"\nPlot Data (for external plotting):")
    print(f"Categories: Core_Startup, UE_Registration")
    print(f"MTU_1500: {results_1500['startup_avg']:.3f}, {results_1500['uereg_avg']:.3f}")
    print(f"MTU_65535: {results_65535['startup_avg']:.3f}, {results_65535['uereg_avg']:.3f}")
    print(f"Std_1500: {results_1500['startup_std']:.3f}, {results_1500['uereg_std']:.3f}")
    print(f"Std_65535: {results_65535['startup_std']:.3f}, {results_65535['uereg_std']:.3f}")

if __name__ == '__main__':
    main()