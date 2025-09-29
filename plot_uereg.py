import matplotlib.pyplot as plt

dsa_labels = ["ED25519", "MLDSA44", "MLDSA87"]
reg_times = [267.46, 271.98, 287.38]  # in ms

# Baseline 
baseline = 249.0

# Plot
plt.figure(figsize=(5, 4))

plt.plot(
    dsa_labels,
    reg_times,
    color="black",
    marker="s",       # square marker
    markersize=8,
    linewidth=2.0,    # solid line thickness
)

# Add baseline as dashed red line
plt.axhline(
    y=baseline,
    color="red",
    linestyle="--",
    linewidth=1.2
)

# Labels and limits
plt.ylabel("UE Registration Time (ms)", fontsize=12)
plt.ylim(240, 305)  # tighten to your data range
plt.title("Hybrid ML-KEM-768 & X25519", fontsize=13)

plt.grid(True, linestyle=":", linewidth=0.7, alpha=0.7)

# Save to file
plt.tight_layout()
plt.savefig("hybrid_plot.png", dpi=300)

plt.show()
