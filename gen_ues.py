import csv
import random

def random_hex_16bytes():
    """Generate a random 16-byte (32 hex char) string."""
    return ''.join(random.choice('0123456789abcdef') for _ in range(32))

output_file = "ueransim/ue_list.csv"
num_ues = 100
imsis_prefix = "0010100000000"  # final IMSI is 15 digits

with open(output_file, mode='w', newline='') as csvfile:
    writer = csv.DictWriter(csvfile, fieldnames=['imsi', 'k', 'opc'])
    writer.writeheader()

    for i in range(num_ues):
        imsi = f"{imsis_prefix}{i:02d}"
        k = random_hex_16bytes()
        opc = random_hex_16bytes()
        writer.writerow({'imsi': imsi, 'k': k, 'opc': opc})

print(f"Generated {num_ues} UE entries in {output_file}")
