# Online and Adversarial Models

## Proposed Architecture

Train a Pool agent using PPO against a periodically updated, frozen copy of its own policy.

| Model | Purpose | Update method |
|---|---|---|
| Online model | Learn to play Pool and defeat the current adversary | Standard PPO optimization with perspective-aware GAE |
| Adversarial model | Provide a consistent opponent for the online model | Periodically copy the online actor's parameters |

Initialize the adversarial actor as a copy of the online actor. During each training phase, the adversary remains fixed while the online actor and critic are trained. The online critic evaluates positions for both players; a separate adversarial critic is unnecessary.

## Motivation

- **Stable learning environment:** Keeping the adversary fixed prevents the opponent's behavior from changing with every online policy update.
- **Exploiting weaknesses:** The online model has time to identify and exploit deficiencies in the adversary's strategy.
- **Measurable progress:** Improvement against a fixed opponent can be measured using win rate. Constant self-play against identical policies would instead produce roughly balanced results under balanced starting conditions, even as both improve.
- **Automatic curriculum:** Periodically replacing the adversary with the online model creates new opponents that are intended to be progressively stronger, allowing training to advance beyond defeating random or weak policies. Monotonic improvement is not guaranteed.

## Adversarial Update Methods

At synchronization, copy the online actor's parameters into the adversary:

$$
\bar\theta \leftarrow \theta
$$

The adversarial actor remains frozen until the next synchronization.

### 1. Fixed Number of PPO Updates

Synchronize after a configurable number of completed PPO rollout-and-optimization cycles.

```text
if updates_since_sync >= update_interval:
    synchronize_adversary()
```

This is preferable to a fixed episode count because Pool games can vary substantially in length. A fixed number of episodes may represent very different amounts of experience at different stages of training. Counting PPO updates provides a more consistent amount of optimization against each opponent, especially with fixed rollout sizes and training settings.

### 2. Win-Rate Threshold

Synchronize once the online model demonstrates sufficient success against the current adversary.

```text
if evaluation_win_rate >= win_rate_threshold:
    synchronize_adversary()
```

This produces a performance-based curriculum rather than updating on a predetermined schedule. Use a sufficiently large evaluation sample with balanced starting-player assignments and keep policies fixed during evaluation. The agent may otherwise be promoted prematurely or remain stuck indefinitely against one opponent.

### 3. Hybrid Approach

Combine a minimum training period, a win-rate threshold, and a maximum training period:

```text
if updates_since_sync >= max_updates:
    synchronize_adversary()
elif updates_since_sync >= min_updates and evaluation_win_rate >= win_rate_threshold:
    synchronize_adversary()
```

| Hyperparameter | Description | Example |
|---|---|---:|
| `min_updates` | Minimum PPO updates before promotion | 10 |
| `max_updates` | Maximum PPO updates before a forced synchronization | 100 |
| `win_rate_threshold` | Win rate required for early synchronization | 0.75 |

These are illustrative starting values, not experimentally validated settings. The fixed-update method is a simple initial implementation; the hybrid method can be evaluated later.

Perform synchronization after completing the current training batch and between games. Do not change an opponent midway through a game or mix data from incompatible opponent versions without accounting for the change.

## Potential Concerns

### Temporary Decrease in Performance

After synchronization, the online model's win rate against the adversary should return toward 50% under balanced starting conditions and negligible draws, because the policies are now identical. This does not mean the online policy has become worse: the opponent has changed.

The critic may nevertheless become temporarily inaccurate because its predictions were learned against the previous opponent. This may increase TD errors and advantage variance. Retain the critic and allow it to adapt to the new opponent rather than resetting its learned position evaluation.

### Overfitting and Strategic Cycling

Learning to defeat the current opponent does not guarantee improved performance against all earlier opponents. The online model may forget useful strategies or cycle between counter-strategies.

A possible extension is to retain historical adversarial snapshots and occasionally sample them as training opponents. Independently, evaluate the online model against permanently fixed checkpoints to measure long-term progress rather than relying solely on win rate against the current adversary.

## Related Reading

- [Emergent Complexity via Multi-Agent Competition (Bansal et al., 2017/ICLR 2018)](https://arxiv.org/abs/1710.03748) — competitive PPO, self-play as an automatic curriculum, and training against historical opponents. Most directly relevant to this proposal.
- [Training Intelligent Adversaries Using Self-Play with ML-Agents (Unity, 2020)](https://unity.com/blog/engine-platform/training-intelligent-adversaries-using-self-play-with-ml-agents) — practical motivation for frozen opponents and self-play training.
- [Unity ML-Agents Training Configuration](https://unity-technologies.github.io/ml-agents/Training-Configuration-File/#self-play-settings) — practical opponent-update and historical-sampling hyperparameters.
- [Fictitious Self-Play in Extensive-Form Games (Heinrich, Lanctot and Silver, 2015)](https://proceedings.mlr.press/v37/heinrich15.html) — a related game-theoretic approach to learning against historical strategies; not the same algorithm as periodically copying the latest policy.
