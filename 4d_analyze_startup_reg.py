#!/usr/bin/env python3
import pandas as pd
import numpy as np
import os

# CSV files to process
csv_files = [
    ("4_captures/results_light_scp.csv", "Light", "SCP"),
    ("4_captures/results_heavy_scp.csv", "Heavy", "SCP"),
    ("4_captures/results_light_nrf.csv", "Light", "NRF"),
    ("4_captures/results_heavy_nrf.csv", "Heavy", "NRF"),
]

# Store results for summary
results = {}

print("=" * 90)
print("Startup + Registration Statistics Summary (Sequential Mode)")
print("=" * 90)
print()

for csv_path, crypto, mode in csv_files:
    print(f"File: {csv_path}")
    print(f"  Crypto: {crypto}")
    print(f"  Mode: {mode}")
    print("-" * 90)
    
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
        
        # Calculate statistics for startup time
        startup_mean = startup_times.mean()
        startup_std = startup_times.std()
        startup_count = len(startup_times)
        
        # Calculate statistics for UE registration time
        ue_reg_mean = ue_reg_times.mean()
        ue_reg_std = ue_reg_times.std()
        ue_reg_count = len(ue_reg_times)
        
        print(f"  Startup Time:")
        print(f"    Count:   {startup_count}")
        print(f"    Mean:    {startup_mean:.6f} s")
        print(f"    StdDev:  {startup_std:.6f} s")
        print()
        print(f"  UE Registration Time:")
        print(f"    Count:   {ue_reg_count}")
        print(f"    Mean:    {ue_reg_mean:.6f} s")
        print(f"    StdDev:  {ue_reg_std:.6f} s")
        
        # Store results
        key = f"{crypto}_{mode}"
        results[key] = {
            'startup_mean': startup_mean,
            'startup_std': startup_std,
            'uereg_mean': ue_reg_mean,
            'uereg_std': ue_reg_std
        }
        
    except Exception as e:
        print(f"  ERROR: {e}")
    
    print()
    print()

print("=" * 90)
print("LaTeX Format Summary")
print("=" * 90)
print()

if results:
    for key in sorted(results.keys()):
        data = results[key]
        print(f"{key}:")
        print(f"  Startup:      $ {data['startup_mean']:.2f} \\pm {data['startup_std']:.2f} $")
        print(f"  UE Reg Time:  $ {data['uereg_mean']:.2f} \\pm {data['uereg_std']:.2f} $")
        print()

print("=" * 90)
