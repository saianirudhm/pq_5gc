#!/usr/bin/env python3
"""
Plot CPU utilization statistics from measure_single_combo.sh logs.
Usage: python3 plot_cpu_stats.py <cpu_log_file> [output_plot.png]
"""

import sys
import pandas as pd
import matplotlib.pyplot as plt

def parse_cpu_log(log_file):
    """Parse CPU log file into a DataFrame."""
    df = pd.read_csv(log_file)
    
    # Handle different column formats (old vs new)
    if 'mem_percent' in df.columns:
        # Old format - drop memory columns
        df = df[['timestamp', 'container', 'cpu_percent']]
    
    # Handle both formats: raw floats and percentages with '%' sign
    if df['cpu_percent'].dtype == 'object':
        df['cpu_percent'] = df['cpu_percent'].str.rstrip('%').astype(float)
    
    # Extract container name (remove domain suffix like .localdomain)
    df['container'] = df['container'].str.split('.').str[0]
    
    # Normalize timestamps to start from 0
    df['time'] = df['timestamp'] - df['timestamp'].min()
    
    return df

def plot_cpu_utilization(df, output_file=None):
    """Plot CPU utilization over time for all containers."""
    fig, ax = plt.subplots(1, 1, figsize=(14, 8))
    
    # Plot CPU utilization
    for container in sorted(df['container'].unique()):
        container_data = df[df['container'] == container].sort_values('time')
        ax.plot(container_data['time'], container_data['cpu_percent'], 
                label=container, linewidth=2, alpha=0.8)
    
    ax.set_xlabel('Time (seconds)', fontsize=12)
    ax.set_ylabel('CPU Utilization (%)', fontsize=12)
    ax.set_title('Container CPU Utilization During NF Restart and UE Registration', fontsize=14, fontweight='bold')
    ax.legend(loc='upper right', fontsize=10)
    ax.grid(True, alpha=0.3)
    
    plt.tight_layout()
    
    if output_file:
        plt.savefig(output_file, dpi=300, bbox_inches='tight')
        print(f"[+] Plot saved to {output_file}")
    else:
        plt.show()

def print_statistics(df):
    """Print summary statistics for CPU utilization."""
    print("\n" + "="*60)
    print("CPU Utilization Statistics")
    print("="*60)
    
    for container in sorted(df['container'].unique()):
        container_data = df[df['container'] == container]
        cpu_stats = container_data['cpu_percent']
        
        print(f"\n{container.upper()}:")
        print(f"  Mean CPU:   {cpu_stats.mean():.2f}%")
        print(f"  Max CPU:    {cpu_stats.max():.2f}%")
        print(f"  Min CPU:    {cpu_stats.min():.2f}%")
        print(f"  Std Dev:    {cpu_stats.std():.2f}%")
    
    print("\n" + "="*60)

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(f"Usage: {sys.argv[0]} <cpu_log_file> [output_plot.png]")
        sys.exit(1)
    
    log_file = sys.argv[1]
    
    # Default output: replace .csv with .png in the same directory
    if len(sys.argv) > 2:
        output_file = sys.argv[2]
    else:
        output_file = log_file.replace('.csv', '.png')
    
    print(f"[+] Parsing CPU log: {log_file}")
    df = parse_cpu_log(log_file)
    
    print(f"[+] Found {len(df)} data points for {df['container'].nunique()} containers")
    print(f"[+] Duration: {df['time'].max():.2f} seconds")
    
    print_statistics(df)
    
    print(f"\n[+] Generating plot...")
    plot_cpu_utilization(df, output_file)
    
    print("\n[+] Done!")