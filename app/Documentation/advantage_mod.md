# Advantage Modification

## Advantage Review

In typical Actor Critic learning, an advantage function tells the agent how much *better* an
action is compared to other actions from the
same state. Essentially:

A(s,a) = Q(s,a)-V(s)

Because these values are unknown, we instead use Temporal Difference (TD) errors to estimate the advantage from sampled transitions. These estimates trade off bias (value based estimates often over-estimate value) for variance (direct reward evaluation of a trajectory is subject to randomness especially for longer trajectories due to being a single sample).

### n-Step Advantage

The n-step advantage estimate explicitly defines where we trade off variance of an initial trajectory for the bias of a value function estimate. n-Step advantage is defined:

A_t(n) = sum_l^{n-1} (gamma^l * r_t+l + gamma^n * V(s_{t+n}) - V(s_t))