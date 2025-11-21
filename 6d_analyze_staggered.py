#!/usr/bin/env python3
import pandas as pd
import numpy as np

# Define the CSV files to process
csv_files = [
    ("6_captures/results_heavy_stagger0.05.csv", "6_captures", "Heavy", 0.05),
    ("6_captures/results_light_stagger0.03.csv", "6_captures", "Light", 0.03),
    ("6_nrf/results_light_stagger0.04.csv", "6_nrf", "Light", 0.04),
]

print("=" * 80)
print("Staggered Startup Statistics Summary")
print("=" * 80)
print()

for csv_path, directory, crypto, delay in csv_files:
    print(f"File: {csv_path}")
    print(f"  Directory: {directory}")
    print(f"  Crypto: {crypto}")
    print(f"  Stagger Delay: {delay}s")
    print("-" * 80)
    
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
        print(f"    Average: {startup_mean:.6f} s")
        print(f"    StdDev:  {startup_std:.6f} s")
        print()
        print(f"  UE Registration Time:")
        print(f"    Count:   {ue_reg_count}")
        print(f"    Average: {ue_reg_mean:.6f} s")
        print(f"    StdDev:  {ue_reg_std:.6f} s")
        
    except FileNotFoundError:
        print(f"  ERROR: File not found!")
    except Exception as e:
        print(f"  ERROR: {e}")
    
    print()
    print()

print("=" * 80)
