#!/usr/bin/env python3
import pandas as pd
import matplotlib.pyplot as plt
import numpy as np

# Read the CSV
df = pd.read_csv('delay_sweep.csv')

crypto_types = ['light', 'heavy']
modes = ['scp', 'nrf']
marker_types = {'startup': 'o', 'ue_reg': 's'}
metric_colors = {'startup': 'tab:orange', 'ue_reg': 'tab:blue'}

for crypto in crypto_types:
    for mode in modes:
        fig, axs = plt.subplots(1, 2, figsize=(12, 5), sharex=False)
        fig.suptitle(f'Delay Sweep Results ({crypto.capitalize()} Crypto, {mode.upper()})', fontsize=16)
        df_c = df[(df['crypto'] == crypto) & (df['mode'] == mode)]
        delays = sorted(df_c['delay'].unique())
        x_ticks = np.arange(len(delays))
        width = 0.18

        # Subplot 1: Number of handshakes
        ax = axs[0]
        offset = 0.08  # Offset for side-by-side placement
        # Startup handshakes
        ax.errorbar(x_ticks - offset, df_c['startup_hs_mean'], yerr=df_c['startup_hs_std'],
                    fmt=marker_types['startup'], color=metric_colors['startup'], label='Startup', capsize=8, markersize=4, elinewidth=2, linestyle='None')
        # UE reg handshakes
        ax.errorbar(x_ticks + offset, df_c['reg_hs_mean'], yerr=df_c['reg_hs_std'],
                    fmt=marker_types['ue_reg'], color=metric_colors['ue_reg'], label='UE Reg', capsize=8, markersize=4, elinewidth=2, linestyle='None')
        ax.set_ylabel('Number of Handshakes')
        ax.set_title('Handshakes vs Delay')
        ax.set_xticks(x_ticks)
        ax.set_xticklabels([str(d) for d in delays])
        ax.legend()
        ax.grid(True, linestyle='--', alpha=0.6)

        # Subplot 2: Time
        ax = axs[1]
        # Startup time
        ax.errorbar(x_ticks - offset, df_c['startup_time_mean'], yerr=df_c['startup_time_std'],
                    fmt=marker_types['startup'], color=metric_colors['startup'], label='Startup', capsize=8, markersize=4, elinewidth=2, linestyle='None')
        # UE reg time
        ax.errorbar(x_ticks + offset, df_c['ue_reg_time_mean'], yerr=df_c['ue_reg_time_std'],
                    fmt=marker_types['ue_reg'], color=metric_colors['ue_reg'], label='UE Reg', capsize=8, markersize=4, elinewidth=2, linestyle='None')
        ax.set_ylabel('Time (s)')
        ax.set_title('Time vs Delay')
        ax.set_xticks(x_ticks)
        ax.set_xticklabels([str(d) for d in delays])
        ax.legend()
        ax.grid(True, linestyle='--', alpha=0.6)

        axs[0].set_xlabel('Rolling Delay (s)')
        axs[1].set_xlabel('Rolling Delay (s)')
        plt.tight_layout(rect=[0, 0.03, 1, 0.95])
        plt.savefig(f'delay_sweep_{crypto}_{mode}.png', dpi=300)
        print(f"Saved plot: delay_sweep_{crypto}_{mode}.png")