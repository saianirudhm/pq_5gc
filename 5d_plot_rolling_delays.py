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

def plot_violin(data, delays, title, output_file, output_dir, ylim_startup=(0, 12), ylim_ue_reg=(0, 12), violin_width=0.004, yticks_startup=None, yticks_ue_reg=None):
    """Create violin plot for startup time and UE registration time"""
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(16, 6))
    
    # Prepare data for violin plots
    startup_data = []
    ue_reg_data = []
    positions = []
    delay_labels = []
    
    pos = 0
    for delay in delays:
        if delay in data:
            df = data[delay]
            startup_data.append(df['startup_time'].values)
            # Filter out zeros from UE registration data
            ue_reg_valid = df['ue_reg_time'].values
            ue_reg_valid = ue_reg_valid[ue_reg_valid > 0]
            ue_reg_data.append(ue_reg_valid)
            positions.append(pos)
            # Format label to show exact decimal values
            # Convert to string and remove trailing zeros but keep one decimal if needed
            delay_str = str(delay)
            if '.' in delay_str:
                delay_str = delay_str.rstrip('0')
                # If we stripped all decimals, add one back
                if delay_str.endswith('.'):
                    delay_str = delay_str.rstrip('.')
            delay_labels.append(delay_str)
            pos += 1
            print(f"Delay {delay}: {len(df)} startup points, {len(ue_reg_valid)} valid UE reg points")
    
    # Plot startup time
    parts1 = ax1.violinplot(startup_data, positions=positions, widths=violin_width,
                             showmeans=False, showmedians=False, showextrema=True)
    
    # Customize violin colors for startup
    for pc in parts1['bodies']:
        pc.set_facecolor('#2E5F9E')
        pc.set_alpha(1.0)
    
    # Set extrema bars to black with thin lines
    parts1['cbars'].set_color('black')
    parts1['cbars'].set_linewidth(0.5)
    parts1['cmins'].set_color('black')
    parts1['cmins'].set_linewidth(0.5)
    parts1['cmaxes'].set_color('black')
    parts1['cmaxes'].set_linewidth(0.5)
    
    # Set y-axis limits
    ax1.set_ylim(ylim_startup)
    if yticks_startup is not None:
        ax1.set_yticks(yticks_startup)
    ax1.set_xlabel('Delay $T_{roll}$ (s)', fontsize=24)
    ax1.set_ylabel('Startup Time (s)', fontsize=24)
    ax1.set_title('Startup Time Distribution', fontsize=27)
    ax1.set_xticks(positions)
    ax1.set_xticklabels(delay_labels, rotation=45)
    ax1.tick_params(axis='both', which='major', labelsize=20)
    ax1.grid(True, linestyle='--', alpha=0.3)
    
    # Plot UE registration time
    parts2 = ax2.violinplot(ue_reg_data, positions=positions, widths=violin_width,
                             showmeans=False, showmedians=False, showextrema=True)
    
    # Customize violin colors for UE reg
    for pc in parts2['bodies']:
        pc.set_facecolor('#D9692D')
        pc.set_alpha(1.0)
    
    # Set extrema bars to black with thin lines
    parts2['cbars'].set_color('black')
    parts2['cbars'].set_linewidth(0.5)
    parts2['cmins'].set_color('black')
    parts2['cmins'].set_linewidth(0.5)
    parts2['cmaxes'].set_color('black')
    parts2['cmaxes'].set_linewidth(0.5)
    
    # Set y-axis limits
    ax2.set_ylim(ylim_ue_reg)
    if yticks_ue_reg is not None:
        ax2.set_yticks(yticks_ue_reg)
    ax2.set_xlabel('Delay $T_{roll}$ (s)', fontsize=24)
    ax2.set_ylabel('UE Reg. Time (s)', fontsize=24)
    ax2.set_title('UE Reg. Time Distribution', fontsize=27)
    ax2.set_xticks(positions)
    ax2.set_xticklabels(delay_labels, rotation=45)
    ax2.tick_params(axis='both', which='major', labelsize=20)
    ax2.grid(True, linestyle='--', alpha=0.3)
    
    # Overall title
    fig.suptitle(title, fontsize=27, y=1.02)
    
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
        plot_violin(light_data, light_delays, 
                   'Rolling Restart - Light Cryptography',
                   'rolling_light_crypto.png', input_dir,
                #    ylim_startup=(0.3, 1.2), ylim_ue_reg=(0.25, 0.4),
                   ylim_startup=(0.3, 1.0), ylim_ue_reg=(0.3, 0.4),
                   violin_width=0.4)
    
    # Heavy crypto delays - 7 values from 0.15 to 0.6
    heavy_delays = [0.01, 0.03, 0.05, 0.1, 0.15, 0.3, 0.45, 0.6, 0.8, 1.0, 1.5]
    print("\nLoading heavy crypto data...")
    heavy_data = load_csv_files(input_dir, "results_rolling_delay", heavy_delays, "heavy")
    
    if heavy_data:
        plot_violin(heavy_data, heavy_delays,
                   'Rolling Restart - Heavy Cryptography',
                   'rolling_heavy_crypto.png', input_dir,
                #    ylim_startup=(1.5, 14), ylim_ue_reg=(1.8, 7),
                   ylim_startup=(1.5, 12), ylim_ue_reg=(6, 10),
                   violin_width=0.6, yticks_startup=[2, 4, 6, 8, 10, 12])

if __name__ == "__main__":
    main()
