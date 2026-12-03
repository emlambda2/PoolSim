
import re
from pathlib import Path

import numpy as np
import matplotlib.pyplot as plt

LOG_FILES = {
    1: "seed-1-brown.log",
    2: "seed-2-callisto.log",
    3: "seed-3-europa.log",
    4: "seed-4-deimos.log",
}

ADVERSARY_UPDATE_INTERVAL = 200

OUTPUT_DIR = Path("plots")
OUTPUT_DIR.mkdir(exist_ok=True)

def parse_log(filename):
    text = Path(filename).read_text(errors="replace")
    update_pattern = re.compile(
        r"PPO Update:\s*(\d+)\s*/\s*\d+",
        re.IGNORECASE
    )

    matches = list(update_pattern.finditer(text))

    results = {}

    for i, match in enumerate(matches):
        update = int(match.group(1))

        start = match.end()
        end = matches[i + 1].start() if i + 1 < len(matches) else len(text)

        block = text[start:end]

        def extract(pattern):
            found = re.search(pattern, block, re.IGNORECASE)
            return float(found.group(1)) if found else np.nan

        winrate = extract(
            r"Rolling Winrate:\s*([-+]?\d*\.?\d+)\s*%"
        )

        actor_loss = extract(
            r"Actor Loss:\s*([-+]?\d*\.?\d+(?:[eE][-+]?\d+)?)"
        )

        critic_loss = extract(
            r"Critic Loss:\s*([-+]?\d*\.?\d+(?:[eE][-+]?\d+)?)"
        )

        results[update] = {
            "winrate": winrate,
            "actor_loss": actor_loss,
            "critic_loss": critic_loss,
        }

    return results

seed_results = {}

for seed, filename in LOG_FILES.items():
    print(f"Parsing seed {seed}: {filename}")

    parsed = parse_log(filename)

    if not parsed:
        print(f"  WARNING: No PPO updates found in {filename}")
        continue

    seed_results[seed] = parsed
    print(f"  Found {len(parsed)} updates")


if not seed_results:
    raise RuntimeError("No training updates were found in the supplied logs.")

all_updates = sorted(
    set().union(*(results.keys() for results in seed_results.values()))
)

metrics = ["winrate", "actor_loss", "critic_loss"]

averages = {}
standard_deviations = {}

for metric in metrics:
    values = []

    for seed, results in seed_results.items():
        values.append([
            results.get(update, {}).get(metric, np.nan)
            for update in all_updates
        ])

    values = np.array(values, dtype=float)

    averages[metric] = np.nanmean(values, axis=0)
    standard_deviations[metric] = np.nanstd(
        values, axis=0, ddof=0
    )

def plot_metric(metric, title, ylabel, filename):
    x = np.array(all_updates)
    mean = averages[metric]
    print(title)
    print(mean[-1])
    std = standard_deviations[metric]
    print(std[-1])

    valid = np.isfinite(mean)

    fig, ax = plt.subplots(figsize=(10, 6))

    ax.plot(
        x[valid],
        mean[valid],
        linewidth=2,
        label="Mean across seeds"
    )

    ax.fill_between(
        x[valid],
        mean[valid] - std[valid],
        mean[valid] + std[valid],
        alpha=0.2,
        label="±1 standard deviation"
    )
    max_update = max(all_updates)

    for update in range(
        ADVERSARY_UPDATE_INTERVAL,
        max_update + 1,
        ADVERSARY_UPDATE_INTERVAL
    ):
        ax.axvline(
            update,
            linestyle="--",
            alpha=0.4,
            linewidth=1
        )

    ax.set_title(title)
    ax.set_xlabel("PPO Update")
    ax.set_ylabel(ylabel)
    ax.grid(True, alpha=0.3)
    ax.legend()
    fig.tight_layout()

    output_path = OUTPUT_DIR / filename
    fig.savefig(output_path, dpi=300)
    plt.show()

    print(f"Saved {output_path}")


plot_metric(
    "winrate",
    "Average Win Rate Across Seeds",
    "Rolling Win Rate (%)",
    "winrate.png"
)

plot_metric(
    "actor_loss",
    "Average Actor Loss Across Seeds",
    "Actor Loss",
    "actor_loss.png"
)

plot_metric(
    "critic_loss",
    "Average Critic Loss Across Seeds",
    "Critic Loss",
    "critic_loss.png"
)
