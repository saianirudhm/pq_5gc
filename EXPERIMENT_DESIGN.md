# CPU Utilization Experiment Design

## Objective
Compare CPU overhead of 18 PQC combinations (3 KEMs × 6 DSAs) during 5G core network operations.

## Metrics to Report (Priority Order)

### Primary Metric: Total CPU Time (seconds)
- **What**: Sum of CPU usage across all NF containers during UE registration
- **Why**: Absolute metric, easy to compare, shows real overhead
- **How**: Sum `cpu.stat` usage_usec deltas across all NFs
- **Report**: Mean ± StdDev per crypto combo (bar chart)

### Secondary Metric: Per-NF CPU Time
- **What**: CPU usage breakdown by NF (AMF, SMF, UDM, AUSF, etc.)
- **Why**: Shows which NFs are crypto-heavy
- **How**: Individual cgroup stats per container
- **Report**: Stacked bar chart showing NF contributions

### Tertiary Metric: CPU Efficiency (optional)
- **What**: CPU time / number of handshakes
- **Why**: Normalizes for different handshake counts
- **Report**: Only if handshake counts vary significantly

## Experiment Protocol

### Setup
1. Use existing Docker setup (no CPU limits)
2. Baseline: classical P-256 + RSA/ECDSA
3. Test: 18 PQC combinations
4. Iterations: 10 runs per combination

### Measurement Window
- **Start**: First NF restart (NRF startup)
- **End**: UE registration complete
- **Duration**: ~10-20 seconds per run

### Data Collection
1. Before experiment: Clear all cgroup stats
2. During experiment: Monitor all NF containers continuously
3. After experiment: Calculate delta in cpu.stat usage_usec
4. Convert microseconds to seconds for reporting

## Implementation Steps

1. **Create improved monitoring script** that:
   - Collects cgroup stats from ALL NFs before/after
   - Calculates total CPU-seconds used
   - Outputs per-NF breakdown

2. **Modify measurement script** to:
   - Call monitor at start/end of each iteration
   - Save CPU data per crypto combo
   - Calculate statistics across iterations

3. **Create analysis script** that:
   - Aggregates CPU data across all combos
   - Generates comparison plots
   - Outputs summary table

## Deliverables for Paper

1. **Figure**: Bar chart of total CPU time per crypto combo
   - X-axis: 18 combinations (grouped by KEM)
   - Y-axis: CPU seconds
   - Error bars: Standard deviation

2. **Figure**: Stacked bar showing per-NF breakdown (top 3-5 combos)
   - Shows which NFs consume most CPU

3. **Table**: Summary statistics
   - Columns: KEM, DSA, Total CPU (s), Handshakes, CPU/handshake
   - Sorted by total CPU

## Why This Approach Works

1. **Absolute metric**: CPU-seconds is concrete, not relative
2. **Fair comparison**: All combos measured identically
3. **Actionable**: Shows real resource cost
4. **Quick**: Reuses existing infrastructure
5. **Publishable**: Standard metric in systems papers

## Alternative: If Time is Very Limited

**Minimum viable experiment**:
- Pick 6 representative combinations:
  - Baseline: P-256 + ED25519
  - Light PQC: MLKEM512 + MLDSA44
  - Medium: MLKEM512 + Falcon512
  - Heavy: HQC256 + SPHINCS+
  - Mixed: MLKEM512 + SPHINCS+
  - Mixed: HQC256 + MLDSA44
- Focus only on total CPU time
- 10 iterations each = 60 runs total (~30 minutes)
