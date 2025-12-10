#!/usr/bin/env python3
import pandas as pd
import numpy as np
import os

# CSV files to process: MTU 1500 and MTU 65535 for both SCP and NRF
csv_files = [
    ("7_captures/results_rolling_mtu1500_scp_heavy.csv", "SCP", 1500),
    ("7_captures/results_rolling_mtu65535_scp_heavy.csv", "SCP", 65535),
    ("7_captures/results_rolling_mtu1500_nrf_heavy.csv", "NRF", 1500),
    ("7_captures/results_rolling_mtu65535_nrf_heavy.csv", "NRF", 65535),
]

# Store results: {mode: {mtu: {metric: value}}}
results = {}

print("=" * 100)
print("MTU Impact Analysis (1500 vs 65535) - Heavy Crypto with Rolling 0.05s Delay")
print("=" * 100)
print()

for csv_path, mode, mtu in csv_files:
    print(f"File: {csv_path}")
    print(f"  Mode: {mode}")
    print(f"  MTU: {mtu}")
    print("-" * 100)
    
    if not os.path.exists(csv_path):
        print(f"  ERROR: File not found!")
        print()
        continue
    
    try:
        # Load CSV
        df = pd.read_csv(csv_path)
        
        # Filter out N/A values and convert to numeric
        startup_times = pd.to_numeric(df['startup_time'], errors='coerce').dropna()
        ue_reg_times = pd.to_numeric(df['ue_reg_time'], errors='coerce').dropna()
        
        # Calculate statistics
        startup_mean = startup_times.mean()
        startup_std = startup_times.std()
        ue_reg_mean = ue_reg_times.mean()
        ue_reg_std = ue_reg_times.std()
        
        print(f"  Startup Time:      {startup_mean:.6f} ± {startup_std:.6f} s")
        print(f"  UE Registration:   {ue_reg_mean:.6f} ± {ue_reg_std:.6f} s")
        
        # Store results
        if mode not in results:
            results[mode] = {}
        results[mode][mtu] = {
            'startup_mean': startup_mean,
            'startup_std': startup_std,
            'uereg_mean': ue_reg_mean,
            'uereg_std': ue_reg_std
        }
        
    except Exception as e:
        print(f"  ERROR: {e}")
    
    print()

print("=" * 100)
print("MTU Comparison: Percentage Reduction (65535 vs 1500)")
print("=" * 100)
print()

for mode in sorted(results.keys()):
    if 1500 in results[mode] and 65535 in results[mode]:
        data_1500 = results[mode][1500]
        data_65535 = results[mode][65535]
        
        # Calculate percentage reduction
        startup_reduction = ((data_1500['startup_mean'] - data_65535['startup_mean']) / data_1500['startup_mean']) * 100
        uereg_reduction = ((data_1500['uereg_mean'] - data_65535['uereg_mean']) / data_1500['uereg_mean']) * 100
        
        print(f"{mode}:")
        print(f"  Startup Time Reduction:        {startup_reduction:+.2f}%")
        print(f"  UE Registration Reduction:     {uereg_reduction:+.2f}%")
        print()

print("=" * 100)
