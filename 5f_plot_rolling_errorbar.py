#!/usr/bin/env python3
import pandas as pd
import matplotlib
import matplotlib.pyplot as plt
import numpy as np
import glob
import re
import sys
import os

# Use Type 42 (TrueType) fonts for publication-quality outputs
matplotlib.rcParams['pdf.fonttype'] = 42
matplotlib.rcParams['ps.fonttype'] = 42

def load_csv_files(input_dir, pattern, delays, crypto_type):
    """Load all CSV files matching pattern for given delays and crypto type"""
    data = {}
    for delay in delays:
        csv_file = os.path.join(input_dir, f"results_rolling_delay{delay}_{crypto_type}.csv")
        try:
            df = pd.read_csv(csv_file)
            data[delay] = df
            print(f"Loaded {csv_file}: {len(df)} rows")
        except FileNotFoundError:
            print(f"Warning: {csv_file} not found, skipping")
    return data

def plot_errorbar(data, delays, title, output_file, output_dir, ylim_startup=(0, 12), ylim_ue_reg=(0, 12)):
    """Create error bar plot for startup time and UE registration time"""
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(16, 6))
    
    # Prepare data for error bar plots
    startup_means = []
    startup_stds = []
    ue_reg_means = []
    ue_reg_stds = []
    positions = []
    
    for delay in delays:
        if delay in data:
            df = data[delay]
            
            # Startup time statistics
            startup_values = pd.to_numeric(df['startup_time'], errors='coerce').dropna()
            startup_means.append(startup_values.mean())
            startup_stds.append(startup_values.std())
            
            # UE registration time statistics (filter out zeros)
            ue_reg_values = pd.to_numeric(df['ue_reg_time'], errors='coerce').dropna()
            ue_reg_values = ue_reg_values[ue_reg_values > 0]
            ue_reg_means.append(ue_reg_values.mean())
            ue_reg_stds.append(ue_reg_values.std())
            
            positions.append(delay)
            print(f"Delay {delay}: Startup mean={startup_values.mean():.4f} std={startup_values.std():.4f}, "
                  f"UE reg mean={ue_reg_values.mean():.4f} std={ue_reg_values.std():.4f}")
    
    # Plot startup time with error bars
    ax1.errorbar(positions, startup_means, yerr=startup_stds, 
                 fmt='o', capsize=5, capthick=2, markersize=8,
                 color='#4A90E2', ecolor='#4A90E2', alpha=0.8)
    
    # Set y-axis limits
    ax1.set_ylim(ylim_startup)
    ax1.set_xlabel('Delay (s)', fontsize=18)
    ax1.set_ylabel('Startup Time (s)', fontsize=18)
    ax1.set_title('NF Startup Time', fontsize=21)
    ax1.tick_params(axis='both', which='major', labelsize=15)
    ax1.grid(True, linestyle='--', alpha=0.3)
    
    # Plot UE registration time with error bars
    ax2.errorbar(positions, ue_reg_means, yerr=ue_reg_stds,
                 fmt='o', capsize=5, capthick=2, markersize=8,
                 color='#FF8C42', ecolor='#FF8C42', alpha=0.8)
    
    # Set y-axis limits
    ax2.set_ylim(ylim_ue_reg)
    ax2.set_xlabel('Delay (s)', fontsize=18)
    ax2.set_ylabel('UE Registration Time (s)', fontsize=18)
    ax2.set_title('UE Registration Time', fontsize=21)
    ax2.tick_params(axis='both', which='major', labelsize=15)
    ax2.grid(True, linestyle='--', alpha=0.3)
    
    # Overall title
    fig.suptitle(title, fontsize=24, y=1.02)
    
    plt.tight_layout()
    output_path = os.path.join(output_dir, output_file)
    plt.savefig(output_path, dpi=300, bbox_inches='tight')
    print(f"Saved {output_path}")

def main():
    # Get input directory from command line (output goes to same directory)
    input_dir = sys.argv[1] if len(sys.argv) > 1 else "5_captures"
    
    print(f"Directory: {input_dir}")
    print()
    
    # Light crypto delays - 7 values from 0.01 to 0.04
    light_delays = [0.01, 0.02, 0.03, 0.04, 0.06, 0.08, 0.1]
    print("Loading light crypto data...")
    light_data = load_csv_files(input_dir, "results_rolling_delay", light_delays, "light")
    
    if light_data:
        plot_errorbar(light_data, light_delays, 
                   'Rolling Restart - Light Crypto (P-256 + ED25519)',
                   'rolling_light_crypto_errorbar.png', input_dir,
                #    ylim_startup=(0.3, 1.2), ylim_ue_reg=(0.25, 5))
                   ylim_startup=(0.3, 1.0), ylim_ue_reg=(0.3, 0.4))
    
    # Heavy crypto delays - 7 values from 0.15 to 0.6
    heavy_delays = [0.15, 0.3, 0.45, 0.6, 0.8, 1.0, 1.5]
    print("\nLoading heavy crypto data...")
    heavy_data = load_csv_files(input_dir, "results_rolling_delay", heavy_delays, "heavy")
    
    if heavy_data:
        plot_errorbar(heavy_data, heavy_delays,
                   'Rolling Restart - Heavy Crypto (HQC-128 + SLHDSA(s))',
                   'rolling_heavy_crypto_errorbar.png', input_dir,
                #    ylim_startup=(2.5, 14), ylim_ue_reg=(1.8, 6))
                   ylim_startup=(2.5, 12), ylim_ue_reg=(6, 10))

if __name__ == "__main__":
    main()
