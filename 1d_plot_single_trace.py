#!/usr/bin/env python3
"""
Plot CPU utilization trace for a single NF.
Useful for detailed analysis of individual network function behavior.

Usage: python3 1d_plot_single_trace.py [nf_name] [trace_directory] [output_plot.png]
"""

import sys
import os
import pandas as pd
import matplotlib
import matplotlib.pyplot as plt
import numpy as np

# Use Type 42 (TrueType) fonts for publication-quality outputs
matplotlib.rcParams['pdf.fonttype'] = 42
matplotlib.rcParams['ps.fonttype'] = 42

def parse_trace_file(trace_file):
    """Parse a single trace file."""
    df = pd.read_csv(trace_file)
    
    # Extract container name
    df['container'] = df['container'].str.split('.').str[0]
    
    # Normalize timestamps to start from 0
    df['time'] = df['timestamp'] - df['timestamp'].min()
    
    return df

def plot_single_trace(nf_name, trace_dir, output_file=None):
    """Plot CPU trace for a single NF."""
    
    trace_file = os.path.join(trace_dir, f'{nf_name}_trace.csv')
    
    if not os.path.exists(trace_file):
        print(f"Error: Trace file not found: {trace_file}")
        print(f"\nAvailable traces in {trace_dir}:")
        for f in sorted(os.listdir(trace_dir)):
            if f.endswith('_trace.csv'):
                print(f"  - {f.replace('_trace.csv', '')}")
        sys.exit(1)
    
    print(f"[+] Loading trace: {trace_file}")
    df = parse_trace_file(trace_file)
    print(f"  Samples: {len(df)}")
    print(f"  Duration: {df['time'].max():.2f} seconds")
    
    # Create figure
    fig, ax = plt.subplots(figsize=(12, 6))
    
    # Plot the trace
    ax.plot(df['time'], df['cpu_percent'], 
            color='#2E86AB', linewidth=2, alpha=0.9, label='CPU %')
    
    # Fill area under curve
    ax.fill_between(df['time'], df['cpu_percent'], 
                    alpha=0.3, color='#2E86AB')
    
    # Calculate statistics
    mean_cpu = df['cpu_percent'].mean()
    max_cpu = df['cpu_percent'].max()
    min_cpu = df['cpu_percent'].min()
    std_cpu = df['cpu_percent'].std()
    
    # Add horizontal line for mean
    ax.axhline(y=mean_cpu, color='#A23B72', linestyle='--', 
               linewidth=1.5, alpha=0.7, label=f'Mean: {mean_cpu:.1f}%')
    
    # Styling
    ax.set_title(f'{nf_name.upper()} CPU Utilization During Startup and First Registration', 
                 fontsize=21, fontweight='bold')
    ax.set_xlabel('Time (seconds)', fontsize=21)
    ax.set_ylabel('CPU Utilization (%)', fontsize=21)
    ax.tick_params(axis='both', which='major', labelsize=18)
    ax.grid(True, alpha=0.3, linestyle='--')
    ax.set_ylim(bottom=0)
    ax.legend(loc='upper right', fontsize=14)
    
    plt.tight_layout()
    
    if output_file:
        plt.savefig(output_file, dpi=300, bbox_inches='tight')
        print(f"\n[+] Plot saved to {output_file}")
    else:
        plt.show()
    
    # Print detailed statistics
    print("\n" + "="*50)
    print(f"CPU Utilization Statistics for {nf_name.upper()}")
    print("="*50)
    print(f"Mean:        {mean_cpu:>8.2f}%")
    print(f"Peak:        {max_cpu:>8.2f}%")
    print(f"Min:         {min_cpu:>8.2f}%")
    print(f"Std Dev:     {std_cpu:>8.2f}%")
    print(f"Median:      {df['cpu_percent'].median():>8.2f}%")
    print(f"95th %ile:   {df['cpu_percent'].quantile(0.95):>8.2f}%")
    print("="*50 + "\n")

if __name__ == "__main__":
    # Parse arguments
    nf_name = sys.argv[1] if len(sys.argv) > 1 else "amf"
    trace_dir = sys.argv[2] if len(sys.argv) > 2 else "1_cpu_traces"
    
    # Default output filename
    if len(sys.argv) > 3:
        output_file = sys.argv[3]
    else:
        output_file = os.path.join(trace_dir, f'{nf_name}_trace_plot.png')
    
    if not os.path.isdir(trace_dir):
        print(f"Error: Directory not found: {trace_dir}")
        sys.exit(1)
    
    print(f"[+] Processing trace for: {nf_name.upper()}")
    print(f"[+] Trace directory: {trace_dir}")
    
    # Generate plot
    plot_single_trace(nf_name, trace_dir, output_file)
    
    print("[+] Done!")
