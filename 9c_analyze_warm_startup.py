#!/usr/bin/env python3
import re
import sys
import os
import pandas as pd

# Default paths
RESULTS_DIR = "9_results"
COLD_STARTUP_CSV = os.path.join(RESULTS_DIR, "results_cold_startup.csv")
UE_LOG_FILE = os.path.join(RESULTS_DIR, "ue_times_warm_startup.log")

def parse_cold_startup_csv(csv_file):
    """Parse cold startup times from CSV file."""
    if not os.path.exists(csv_file):
        return None
    
    try:
        df = pd.read_csv(csv_file)
        times = pd.to_numeric(df['cold_startup_time'], errors='coerce').dropna()
        return times.tolist() if len(times) > 0 else None
    except Exception as e:
        print(f"Error parsing CSV: {e}")
        return None

def parse_ue_times(log_file):
    """Parse UE registration times from log file."""
    times = []
    
    if not os.path.exists(log_file):
        return None
    
    with open(log_file, "r") as f:
        for line in f:
            # Extract the number after 'Time(ns):'
            match = re.search(r"Time\(ns\):\s*([\d\.]+)", line)
            if match:
                times.append(float(match.group(1)))
    
    return times if times else None

def calculate_stats(times):
    """Calculate mean and standard deviation."""
    if not times or len(times) == 0:
        return None
    
    mean = sum(times) / len(times)
    variance = sum((t - mean) ** 2 for t in times) / len(times)
    std_dev = variance ** 0.5
    
    return {
        'count': len(times),
        'mean': mean,
        'std': std_dev,
        'min': min(times),
        'max': max(times)
    }

def main():
    print("=" * 80)
    print("Warm Start Analysis - Cold Startup + Warm Registration Times")
    print("=" * 80)
    print()
    
    # Parse cold startup CSV
    print(f"Parsing cold startup CSV: {COLD_STARTUP_CSV}")
    cold_times = parse_cold_startup_csv(COLD_STARTUP_CSV)
    
    if cold_times:
        stats = calculate_stats(cold_times)
        if stats:
            print(f"Cold Startup Time:")
            print(f"  Count:                 {stats['count']}")
            print(f"  Average:               {stats['mean']:.6f} s")
            print(f"  Std Dev:               {stats['std']:.6f} s")
            print(f"  Min:                   {stats['min']:.6f} s")
            print(f"  Max:                   {stats['max']:.6f} s")
            cold_stats = stats
    else:
        print(f"No cold startup data found in CSV.")
        cold_stats = None
    
    print()
    
    # Parse UE log file
    print(f"Parsing UE log file: {UE_LOG_FILE}")
    ue_times = parse_ue_times(UE_LOG_FILE)
    
    if ue_times:
        stats = calculate_stats(ue_times)
        if stats:
            print(f"Warm UE Registration Time:")
            print(f"  Count:                 {stats['count']}")
            print(f"  Average:               {stats['mean']:.6f} s")
            print(f"  Std Dev:               {stats['std']:.6f} s")
            print(f"  Min:                   {stats['min']:.6f} s")
            print(f"  Max:                   {stats['max']:.6f} s")
            warm_stats = stats
    else:
        print(f"No UE registration times found in log file.")
        warm_stats = None
    
    print()
    print("=" * 80)
    print("LaTeX Format Summary")
    print("=" * 80)
    if cold_stats:
        print(f"Cold Startup:           $ {cold_stats['mean']:.2f} \\pm {cold_stats['std']:.2f} $")
    if warm_stats:
        print(f"Warm UE Reg Time:       $ {warm_stats['mean']:.2f} \\pm {warm_stats['std']:.2f} $")
    print()

if __name__ == "__main__":
    main()
