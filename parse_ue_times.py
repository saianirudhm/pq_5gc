# parse_ue_times.py
import re
import sys

# Get log file from command line argument, or use default
if len(sys.argv) > 1:
    log_file = sys.argv[1]
else:
    log_file = "ue_logs/ue_times.log"

times = []

with open(log_file, "r") as f:
    for line in f:
        # extract the number after 'Time(ns):'
        match = re.search(r"Time\(ns\):\s*([\d\.]+)", line)
        if match:
            times.append(float(match.group(1)))

if times:
    avg = sum(times) / len(times)
    variance = sum((t - avg) ** 2 for t in times) / len(times)
    std_dev = variance ** 0.5
    
    print(f"Number of entries: {len(times)}")
    print(f"Average Time (ns): {avg:.2f} ± {std_dev:.2f}")
    print(f"Average Time (s):  {avg/1e9:.6f} ± {std_dev/1e9:.6f}")
else:
    print("No valid time entries found.")
