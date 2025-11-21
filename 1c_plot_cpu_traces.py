#!/usr/bin/env python3
"""
Plot CPU utilization traces with separate subplots for each NF.
This allows better visibility of individual NF behavior and peak detection.

Usage: python3 plot_cpu_traces.py <trace_directory> [output_plot.png]
"""

import sys
import os
import glob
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

def plot_traces_separate(trace_dir, output_file=None):
    """Plot CPU traces with each NF in a separate subplot."""
    
    # Find all trace files
    trace_files = sorted(glob.glob(os.path.join(trace_dir, '*_trace.csv')))
    
    if not trace_files:
        print(f"Error: No trace files found in {trace_dir}")
        sys.exit(1)
    
    print(f"[+] Found {len(trace_files)} trace files")
    
    # Parse all traces
    traces = {}
    for trace_file in trace_files:
        nf_name = os.path.basename(trace_file).replace('_trace.csv', '')
        df = parse_trace_file(trace_file)
        traces[nf_name] = df
        print(f"  Loaded: {nf_name} ({len(df)} samples)")
    
    # Create subplots - 2 columns for better space usage
    n_nfs = len(traces)
    n_cols = 2
    n_rows = (n_nfs + 1) // 2
    
    fig, axes = plt.subplots(n_rows, n_cols, figsize=(14, 3*n_rows))
    fig.suptitle('Per-NF CPU Utilization During Network Function Restart', 
                 fontsize=16, fontweight='bold')
    
    # Flatten axes array for easier iteration
    axes = axes.flatten() if n_nfs > 1 else [axes]
    
    # Color map for visual appeal
    colors = plt.cm.tab20(np.linspace(0, 1, n_nfs))
    
    # Plot each NF in its own subplot
    for idx, (nf_name, df) in enumerate(sorted(traces.items())):
        ax = axes[idx]
        
        # Plot the trace
        ax.plot(df['time'], df['cpu_percent'], 
                color=colors[idx], linewidth=1.5, alpha=0.8)
        
        # Fill area under curve for better visibility
        ax.fill_between(df['time'], df['cpu_percent'], 
                        alpha=0.3, color=colors[idx])
        
        # Styling
        ax.set_title(f'{nf_name.upper()}', fontsize=12, fontweight='bold')
        ax.set_xlabel('Time (s)', fontsize=10)
        ax.set_ylabel('CPU %', fontsize=10)
        ax.grid(True, alpha=0.3, linestyle='--')
        ax.set_ylim(bottom=0)
        
        # Add statistics as text
        mean_cpu = df['cpu_percent'].mean()
        max_cpu = df['cpu_percent'].max()
        ax.text(0.98, 0.95, f'Mean: {mean_cpu:.1f}%\nPeak: {max_cpu:.1f}%',
                transform=ax.transAxes,
                verticalalignment='top',
                horizontalalignment='right',
                bbox=dict(boxstyle='round', facecolor='wheat', alpha=0.5),
                fontsize=9)
    
    # Hide any unused subplots
    for idx in range(n_nfs, len(axes)):
        axes[idx].axis('off')
    
    plt.tight_layout()
    
    if output_file:
        plt.savefig(output_file, dpi=300, bbox_inches='tight')
        print(f"\n[+] Plot saved to {output_file}")
    else:
        plt.show()

def print_summary_statistics(trace_dir):
    """Print summary statistics for all traces."""
    trace_files = sorted(glob.glob(os.path.join(trace_dir, '*_trace.csv')))
    
    print("\n" + "="*70)
    print("CPU Utilization Summary Statistics")
    print("="*70)
    print(f"{'NF':<12} {'Mean':<10} {'Peak':<10} {'Min':<10} {'Std Dev':<10}")
    print("-"*70)
    
    all_stats = []
    for trace_file in trace_files:
        nf_name = os.path.basename(trace_file).replace('_trace.csv', '')
        df = parse_trace_file(trace_file)
        
        mean_cpu = df['cpu_percent'].mean()
        max_cpu = df['cpu_percent'].max()
        min_cpu = df['cpu_percent'].min()
        std_cpu = df['cpu_percent'].std()
        
        print(f"{nf_name:<12} {mean_cpu:>8.2f}%  {max_cpu:>8.2f}%  {min_cpu:>8.2f}%  {std_cpu:>8.2f}%")
        
        all_stats.append({
            'nf': nf_name,
            'mean': mean_cpu,
            'peak': max_cpu,
            'min': min_cpu,
            'std': std_cpu
        })
    
    print("="*70)
    
    # Find top consumers
    all_stats.sort(key=lambda x: x['mean'], reverse=True)
    print("\nTop 3 CPU Consumers (by mean):")
    for i, stat in enumerate(all_stats[:3], 1):
        print(f"  {i}. {stat['nf']}: {stat['mean']:.2f}%")
    
    print("\nTop 3 Peak CPU (by max):")
    all_stats.sort(key=lambda x: x['peak'], reverse=True)
    for i, stat in enumerate(all_stats[:3], 1):
        print(f"  {i}. {stat['nf']}: {stat['peak']:.2f}%")
    
    print("="*70 + "\n")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        # Default to 1_cpu_traces if no argument provided
        trace_dir = "1_cpu_traces"
    else:
        trace_dir = sys.argv[1]
    
    # Default output
    if len(sys.argv) > 2:
        output_file = sys.argv[2]
    else:
        output_file = os.path.join(trace_dir, '1_cpu_traces_plot.png')
    
    if not os.path.isdir(trace_dir):
        print(f"Error: Directory not found: {trace_dir}")
        sys.exit(1)
    
    print(f"[+] Processing traces from: {trace_dir}")
    
    # Print statistics
    print_summary_statistics(trace_dir)
    
    # Generate plot
    print(f"[+] Generating separate subplot visualization...")
    plot_traces_separate(trace_dir, output_file)
    
    print("\n[+] Done!")
