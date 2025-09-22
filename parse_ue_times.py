# parse_ue_times.py
import re

# Path to your log file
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
    print(f"Number of entries: {len(times)}")
    print(f"Average Time (ns): {avg}")
else:
    print("No valid time entries found.")
