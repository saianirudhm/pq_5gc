# CPU Utilization Experiment - Quick Start

## Summary of Approach

We measure **absolute CPU time consumed** (in seconds) rather than percentages because:
1. It's an absolute metric (not relative to available CPU)
2. Directly comparable across all crypto combinations
3. Shows real resource cost of PQC algorithms
4. Standard metric in systems papers

## Files Created

1. **snapshot_cpu.sh** - Takes CPU usage snapshot from all NF containers
2. **measure_cpu_single.sh** - Measures CPU for one iteration of one combo
3. **measure_cpu_all.sh** - Runs full experiment across multiple combos
4. **plot_cpu_results.py** - Generates comparison plots
5. **EXPERIMENT_DESIGN.md** - Detailed experiment rationale

## How to Run

### Option 1: Full Experiment (12 combinations, ~2 hours)
```bash
cd /home/sai/pqcrypto/pq_5gc
./measure_cpu_all.sh 10  # 10 iterations per combo
./plot_cpu_results.py
```

### Option 2: Quick Test (1 combo, ~1 minute)
```bash
# Test with MLKEM512 + MLDSA44
echo "iteration,total_cpu_sec" > cpu_results/MLKEM512_MLDSA44_summary.csv
./measure_cpu_single.sh MLKEM512 MLDSA44 1 cpu_results
```

### Option 3: Custom Combinations
Edit `measure_cpu_all.sh` to modify the `COMBINATIONS` array.

## Output Files

- `cpu_results/SUMMARY.csv` - Mean and std dev for each combo
- `cpu_results/{KEM}_{DSA}_summary.csv` - Raw data per combo
- `cpu_results/{KEM}_{DSA}_iter{N}_per_nf.csv` - Per-NF breakdown
- `cpu_results/cpu_comparison.png` - Visualization

## What Gets Measured

**Start point**: Before NF restart (baseline CPU usage)
**End point**: After UE registration completes
**Duration**: Typically 10-20 seconds

**Containers monitored**: nrf, scp, ausf, udr, udm, smf, upf, amf, pcf, bsf

## Key Metrics

1. **Total CPU-seconds**: Sum across all NFs (PRIMARY)
2. **Per-NF breakdown**: Shows which NFs are crypto-heavy (SECONDARY)
3. **Standard deviation**: Measure of consistency

## For Your Paper

### Figure 1: Bar chart
- X-axis: 12+ crypto combinations
- Y-axis: Total CPU time (seconds)
- Error bars: Standard deviation
- Sorted by CPU consumption

### Figure 2: Stacked bar (optional)
- Top 5 heaviest combinations
- Shows per-NF contribution
- Identifies bottleneck NFs

### Table: Summary statistics
```
| KEM       | DSA           | CPU (s) | Std Dev |
|-----------|---------------|---------|---------|
| P256      | ED25519       | 2.34    | 0.12    |
| MLKEM512  | MLDSA44       | 3.45    | 0.15    |
| ...       | ...           | ...     | ...     |
```

## Troubleshooting

If snapshot_cpu.sh fails:
```bash
# Test manually on one container
docker exec nrf awk -F: '$1==0 {print $3}' /proc/1/cgroup
docker exec nrf cat /sys/fs/cgroup/cpu.stat
```

If measure_cpu_single.sh fails:
```bash
# Run with debug output
bash -x ./measure_cpu_single.sh MLKEM512 MLDSA44 1 cpu_results
```

## Time Estimates

- Single iteration: ~30 seconds
- Single combo (10 iters): ~5 minutes
- Full experiment (12 combos): ~1 hour
- Analysis + plots: ~5 minutes

## Next Steps

1. **Test the infrastructure**: Run a single combo test
2. **Verify output**: Check cpu_results/ directory
3. **Run full experiment**: Execute measure_cpu_all.sh
4. **Generate plots**: Run plot_cpu_results.py
5. **Analyze results**: Review SUMMARY.csv and plots

## Questions Answered

✓ Can we use ps? → Yes, but cgroups are better for containers
✓ Can we sum CPU? → Yes, this is the PRIMARY metric
✓ Per-NF vs total? → Report BOTH
✓ Limit CPU? → No need, measure actual consumption
✓ What to report? → Total CPU-seconds (absolute metric)
