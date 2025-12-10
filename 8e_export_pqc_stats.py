#!/usr/bin/env python3
"""
Export PQC performance statistics to CSV.
Calculates mean and stddev for all KEM+DSA combinations.

Usage: ./8e_export_pqc_stats.py [directory]
       Default directory: 8_captures
       Output: 8_captures/pqc_statistics.csv
"""

import os
import sys
import csv
import glob
from collections import defaultdict

def parse_csv_files(directory):
    """Parse all CSV files in directory and extract statistics."""
    # Baseline values for percentage calculation
    baselines = {
        'scp': {'startup': 0.42},
        'nrf': {'startup': 0.37},
        'uereg': 0.25  # Same for both SCP and NRF
    }
    
    data = defaultdict(lambda: defaultdict(lambda: {'startup_mean': 0, 'startup_std': 0, 
                                                      'uereg_mean': 0, 'uereg_std': 0}))
    
    csv_files = glob.glob(os.path.join(directory, "*.csv"))
    
    for csv_file in csv_files:
        # Extract KEM, DSA, and mode from filename (e.g., hqc128_ED25519_scp.csv)
        basename = os.path.basename(csv_file)
        parts = basename.replace('.csv', '').split('_')
        
        # Expected format: {kem}_{dsa}_{mode}.csv
        if len(parts) >= 3:
            kem = parts[0]
            dsa = parts[1]
            mode = parts[2]  # 'scp' or 'nrf'
            
            # Read CSV and calculate statistics
            startup_times = []
            uereg_times = []
            
            try:
                with open(csv_file, 'r') as f:
                    reader = csv.DictReader(f)
                    for row in reader:
                        try:
                            startup_times.append(float(row['startup_time']))
                            uereg_times.append(float(row['ue_reg_time']))
                        except (ValueError, KeyError):
                            pass
                
                if startup_times and uereg_times:
                    # Calculate means and standard deviations
                    startup_mean = sum(startup_times) / len(startup_times)
                    startup_var = sum((x - startup_mean)**2 for x in startup_times) / len(startup_times)
                    startup_std = startup_var ** 0.5
                    
                    uereg_mean = sum(uereg_times) / len(uereg_times)
                    uereg_var = sum((x - uereg_mean)**2 for x in uereg_times) / len(uereg_times)
                    uereg_std = uereg_var ** 0.5
                    
                    data[mode][(kem, dsa)] = {
                        'startup_mean': startup_mean,
                        'startup_std': startup_std,
                        'uereg_mean': uereg_mean,
                        'uereg_std': uereg_std
                    }
            except Exception as e:
                print(f"Error processing {csv_file}: {e}")
    
    return data, baselines

def main():
    # Get directory from command line argument or use default
    results_dir = sys.argv[1] if len(sys.argv) > 1 else "8_captures"
    
    if not os.path.exists(results_dir):
        print(f"Error: Directory {results_dir} not found")
        return
    
    print(f"[+] Parsing CSV files from {results_dir}...")
    data, baselines = parse_csv_files(results_dir)
    
    if not data:
        print("No valid data found")
        return
    
    print(f"[+] Found data for modes: {list(data.keys())}")
    
    # Define order for KEMs and DSAs
    kem_order = ['p256', 'mlkem512', 'hqc128']
    dsa_order = ['ED25519', 'MLDSA44', 'falcon512', 'CROSSrsdp128balanced', 'sphincssha2128fsimple', 'sphincssha2128ssimple']
    
    # Output CSV file
    output_file = os.path.join(results_dir, 'pqc_statistics.csv')
    
    print(f"[+] Writing statistics to {output_file}...")
    
    with open(output_file, 'w', newline='') as f:
        writer = csv.writer(f)
        
        # Write header
        writer.writerow(['Mode', 'KEM', 'DSA', 'Startup_Mean', 'Startup_%_Baseline', 'UEReg_Mean', 'UEReg_%_Baseline'])
        
        # Write data rows
        for mode in sorted(data.keys()):
            for kem in kem_order:
                for dsa in dsa_order:
                    if (kem, dsa) in data[mode]:
                        stats = data[mode][(kem, dsa)]
                        
                        # Calculate percentage of baseline
                        startup_baseline = baselines[mode]['startup']
                        startup_pct = (stats['startup_mean'] / startup_baseline) * 100
                        
                        uereg_baseline = baselines['uereg']
                        uereg_pct = (stats['uereg_mean'] / uereg_baseline) * 100
                        
                        writer.writerow([
                            mode,
                            kem,
                            dsa,
                            f"{stats['startup_mean']:.6f}",
                            f"{startup_pct:.1f}",
                            f"{stats['uereg_mean']:.6f}",
                            f"{uereg_pct:.1f}"
                        ])
    
    print(f"[+] Statistics exported to {output_file}")
    
    # Print summary to terminal in readable format
    print("\n" + "="*100)
    print("PQC PERFORMANCE STATISTICS SUMMARY")
    print("="*100)
    
    # Label mappings
    kem_labels = {'p256': 'P-256', 'mlkem512': 'ML-KEM-512', 'hqc128': 'HQC-128'}
    dsa_labels = {
        'ED25519': 'ECDSA',
        'MLDSA44': 'ML-DSA',
        'falcon512': 'FN-DSA',
        'CROSSrsdp128balanced': 'CROSS',
        'sphincssha2128fsimple': 'SLH-DSA(f)',
        'sphincssha2128ssimple': 'SLH-DSA(s)'
    }
    
    for mode in sorted(data.keys()):
        print(f"\n{mode.upper()} MODE")
        print("-" * 100)
        print(f"{'KEM':<15} {'DSA':<20} {'Startup (s)':<15} {'% Baseline':<15} {'UE Reg (s)':<15} {'% Baseline':<15}")
        print("-" * 100)
        
        for kem in kem_order:
            for dsa in dsa_order:
                if (kem, dsa) in data[mode]:
                    stats = data[mode][(kem, dsa)]
                    
                    # Calculate percentage of baseline
                    startup_baseline = baselines[mode]['startup']
                    startup_pct = (stats['startup_mean'] / startup_baseline) * 100
                    
                    uereg_baseline = baselines['uereg']
                    uereg_pct = (stats['uereg_mean'] / uereg_baseline) * 100
                    
                    print(f"{kem_labels[kem]:<15} {dsa_labels[dsa]:<20} "
                          f"{stats['startup_mean']:<15.6f} {startup_pct:<15.1f}% "
                          f"{stats['uereg_mean']:<15.6f} {uereg_pct:<15.1f}%")
    
    # Print average by KEM
    print("\n" + "="*100)
    print("AVERAGE BY KEM (across all DSAs)")
    print("="*100)
    
    for mode in sorted(data.keys()):
        print(f"\n{mode.upper()} MODE")
        print("-" * 100)
        print(f"{'KEM':<15} {'Startup % Avg':<20} {'UE Reg % Avg':<20}")
        print("-" * 100)
        
        for kem in kem_order:
            startup_pcts = []
            uereg_pcts = []
            
            for dsa in dsa_order:
                if (kem, dsa) in data[mode]:
                    stats = data[mode][(kem, dsa)]
                    startup_baseline = baselines[mode]['startup']
                    startup_pcts.append((stats['startup_mean'] / startup_baseline) * 100)
                    
                    uereg_baseline = baselines['uereg']
                    uereg_pcts.append((stats['uereg_mean'] / uereg_baseline) * 100)
            
            if startup_pcts and uereg_pcts:
                avg_startup = sum(startup_pcts) / len(startup_pcts)
                avg_uereg = sum(uereg_pcts) / len(uereg_pcts)
                print(f"{kem_labels[kem]:<15} {avg_startup:<20.1f}% {avg_uereg:<20.1f}%")
    
    # Print average by DSA
    print("\n" + "="*100)
    print("AVERAGE BY DSA (across all KEMs)")
    print("="*100)
    
    for mode in sorted(data.keys()):
        print(f"\n{mode.upper()} MODE")
        print("-" * 100)
        print(f"{'DSA':<20} {'Startup % Avg':<20} {'UE Reg % Avg':<20}")
        print("-" * 100)
        
        for dsa in dsa_order:
            startup_pcts = []
            uereg_pcts = []
            
            for kem in kem_order:
                if (kem, dsa) in data[mode]:
                    stats = data[mode][(kem, dsa)]
                    startup_baseline = baselines[mode]['startup']
                    startup_pcts.append((stats['startup_mean'] / startup_baseline) * 100)
                    
                    uereg_baseline = baselines['uereg']
                    uereg_pcts.append((stats['uereg_mean'] / uereg_baseline) * 100)
            
            if startup_pcts and uereg_pcts:
                avg_startup = sum(startup_pcts) / len(startup_pcts)
                avg_uereg = sum(uereg_pcts) / len(uereg_pcts)
                print(f"{dsa_labels[dsa]:<20} {avg_startup:<20.1f}% {avg_uereg:<20.1f}%")
    
    # Print relative comparison (PQC as % of classical baseline)
    print("\n" + "="*100)
    print("PQC vs CLASSICAL COMPARISON (as % of P-256 or ECDSA) - AVERAGED ACROSS SCP & NRF")
    print("="*100)
    
    # KEM comparison: ML-KEM and HQC as % of P-256
    print(f"\n{'KEM COMPARISON (% of P-256)':<50}")
    print("-" * 50)
    
    for kem in ['mlkem512', 'hqc128']:
        all_startup_rel = []
        all_uereg_rel = []
        
        for mode in sorted(data.keys()):
            startup_pcts_p256 = []
            uereg_pcts_p256 = []
            
            for dsa in dsa_order:
                if ('p256', dsa) in data[mode]:
                    stats = data[mode][('p256', dsa)]
                    startup_baseline = baselines[mode]['startup']
                    startup_pcts_p256.append((stats['startup_mean'] / startup_baseline) * 100)
                    
                    uereg_baseline = baselines['uereg']
                    uereg_pcts_p256.append((stats['uereg_mean'] / uereg_baseline) * 100)
            
            # Average P-256 baseline for this mode
            if startup_pcts_p256 and uereg_pcts_p256:
                avg_p256_startup = sum(startup_pcts_p256) / len(startup_pcts_p256)
                avg_p256_uereg = sum(uereg_pcts_p256) / len(uereg_pcts_p256)
                
                # Calculate KEM as % of P-256
                startup_pcts_kem = []
                uereg_pcts_kem = []
                
                for dsa in dsa_order:
                    if (kem, dsa) in data[mode]:
                        stats = data[mode][(kem, dsa)]
                        startup_baseline = baselines[mode]['startup']
                        startup_pcts_kem.append((stats['startup_mean'] / startup_baseline) * 100)
                        
                        uereg_baseline = baselines['uereg']
                        uereg_pcts_kem.append((stats['uereg_mean'] / uereg_baseline) * 100)
                
                if startup_pcts_kem and uereg_pcts_kem:
                    avg_kem_startup = sum(startup_pcts_kem) / len(startup_pcts_kem)
                    avg_kem_uereg = sum(uereg_pcts_kem) / len(uereg_pcts_kem)
                    
                    startup_rel = (avg_kem_startup / avg_p256_startup) * 100
                    uereg_rel = (avg_kem_uereg / avg_p256_uereg) * 100
                    
                    all_startup_rel.append(startup_rel)
                    all_uereg_rel.append(uereg_rel)
        
        if all_startup_rel and all_uereg_rel:
            avg_startup_rel = sum(all_startup_rel) / len(all_startup_rel)
            avg_uereg_rel = sum(all_uereg_rel) / len(all_uereg_rel)
            print(f"{kem_labels[kem]:<20} Startup: {avg_startup_rel:6.1f}%  |  UE Reg: {avg_uereg_rel:6.1f}%")
    
    # DSA comparison: PQC DSAs as % of ECDSA
    print(f"\n{'DSA COMPARISON (% of ECDSA)':<50}")
    print("-" * 50)
    
    pqc_dsas = ['MLDSA44', 'falcon512', 'CROSSrsdp128balanced', 'sphincssha2128fsimple', 'sphincssha2128ssimple']
    
    for dsa in pqc_dsas:
        all_startup_rel = []
        all_uereg_rel = []
        
        for mode in sorted(data.keys()):
            startup_pcts_ecdsa = []
            uereg_pcts_ecdsa = []
            
            for kem in kem_order:
                if (kem, 'ED25519') in data[mode]:
                    stats = data[mode][(kem, 'ED25519')]
                    startup_baseline = baselines[mode]['startup']
                    startup_pcts_ecdsa.append((stats['startup_mean'] / startup_baseline) * 100)
                    
                    uereg_baseline = baselines['uereg']
                    uereg_pcts_ecdsa.append((stats['uereg_mean'] / uereg_baseline) * 100)
            
            # Average ECDSA baseline for this mode
            if startup_pcts_ecdsa and uereg_pcts_ecdsa:
                avg_ecdsa_startup = sum(startup_pcts_ecdsa) / len(startup_pcts_ecdsa)
                avg_ecdsa_uereg = sum(uereg_pcts_ecdsa) / len(uereg_pcts_ecdsa)
                
                # Calculate DSA as % of ECDSA
                startup_pcts_dsa = []
                uereg_pcts_dsa = []
                
                for kem in kem_order:
                    if (kem, dsa) in data[mode]:
                        stats = data[mode][(kem, dsa)]
                        startup_baseline = baselines[mode]['startup']
                        startup_pcts_dsa.append((stats['startup_mean'] / startup_baseline) * 100)
                        
                        uereg_baseline = baselines['uereg']
                        uereg_pcts_dsa.append((stats['uereg_mean'] / uereg_baseline) * 100)
                
                if startup_pcts_dsa and uereg_pcts_dsa:
                    avg_dsa_startup = sum(startup_pcts_dsa) / len(startup_pcts_dsa)
                    avg_dsa_uereg = sum(uereg_pcts_dsa) / len(uereg_pcts_dsa)
                    
                    startup_rel = (avg_dsa_startup / avg_ecdsa_startup) * 100
                    uereg_rel = (avg_dsa_uereg / avg_ecdsa_uereg) * 100
                    
                    all_startup_rel.append(startup_rel)
                    all_uereg_rel.append(uereg_rel)
        
        if all_startup_rel and all_uereg_rel:
            avg_startup_rel = sum(all_startup_rel) / len(all_startup_rel)
            avg_uereg_rel = sum(all_uereg_rel) / len(all_uereg_rel)
            print(f"{dsa_labels[dsa]:<20} Startup: {avg_startup_rel:6.1f}%  |  UE Reg: {avg_uereg_rel:6.1f}%")
    print("\n[+] Summary:")
    for mode in sorted(data.keys()):
        count = len(data[mode])
        print(f"  {mode}: {count} combinations")

if __name__ == '__main__':
    main()
