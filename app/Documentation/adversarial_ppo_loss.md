# Adversarial PPO: Actor and Critic Loss

## Motivation

Pool is a two-player zero-sum game in which players can take multiple consecutive shots. A successful shot may retain control, while a miss or foul may transfer control to the opponent. The online agent must therefore account for both its own actions and the opponent's responses when estimating the quality of a shot.

The proposed approach modifies advantage estimation and the selection of training samples, while retaining the standard PPO clipped actor objective.

## Zero-Sum Rewards

Each reward is defined from the perspective of the player taking the shot. The other player receives its negation:

$$
r_{\text{other}} = -r_{\text{acting}}
$$

In particular, when the adversarial model takes a shot:

$$
r_{\text{online}} = -r_{\text{adversary}}
$$

This preserves the zero-sum property: one player's gain is exactly the other player's loss. It permits the value of a future position to be negated when changing player perspective.

## Perspective-Aware Advantage Estimation

Let $V_\phi(s_t,b_t)$ be the online critic's estimate of expected return from the perspective of the acting player, where $b_t$ identifies whether that player is the online agent or the adversary. This distinction is necessary because their policies may differ in strength.

Define the perspective-change factor:

$$
\sigma_t = \begin{cases}
+1 & \text{if the acting player retains control}, \\
-1 & \text{if control passes to the other player}.
\end{cases}
$$

Let $d_t$ indicate whether the transition terminates the game. The modified TD error and GAE recursion are:

$$
\delta_t = r_t + \gamma(1-d_t)\sigma_t V_\phi(s_{t+1},b_{t+1}) - V_\phi(s_t,b_t)
$$

$$
\hat A_t = \delta_t + \gamma\lambda(1-d_t)\sigma_t\hat A_{t+1}
$$

Here, $r_t$ is the acting player's reward, regardless of which player acts. Perspective signs convert future rewards and values to the appropriate player's perspective; do not also negate opponent rewards in this representation, since that would count the perspective change twice.

This allows a trajectory to continue through multiple changes in turn control rather than ending every time the online agent misses. Bootstrap at nonterminal rollout boundaries, but do not propagate GAE across game resets.

## Actor and Critic Losses

| Training operation | Online agent's shots | Adversary's shots |
|---|:---:|:---:|
| Store transition | Yes | Yes |
| Include in GAE calculation | Yes | Yes |
| Include in online critic loss | Yes | Yes |
| Include in online actor loss | Yes | No |
| Update the frozen adversarial model | No | No |

### Critic Loss

The critic is trained on transitions from both players so that it learns to evaluate positions and outcomes throughout the entire game. The value target for each transition is:

$$
y_t = \hat A_t + V_{\phi_{\text{old}}}(s_t,b_t)
$$

Using targets computed and held fixed before optimization, the squared-error critic loss is:

$$
L_V(\phi) = \mathbb{E}_{t\in\mathcal{D}}\left[(V_\phi(s_t,b_t)-y_t)^2\right]
$$

where $\mathcal{D}$ contains both players' transitions.

The adversary's rewards contribute negatively to the online player's return, but **the critic loss itself is not negated**. Squared prediction errors remain nonnegative for both players.

### Actor Loss

Use the standard PPO clipped objective, restricted to the online agent's transitions:

$$
L_\pi(\theta) = -\mathbb{E}_{t\in\mathcal{D}_{\text{online}}}
\left[\min\left(\rho_t\hat A_t,\operatorname{clip}(\rho_t,1-\epsilon,1+\epsilon)\hat A_t\right)\right]
$$

where

$$
\rho_t = \frac{\pi_\theta(a_t\mid s_t)}{\pi_{\theta_{\text{old}}}(a_t\mid s_t)}.
$$

The adversary's actions were sampled from its frozen policy, not the online behavior policy. Excluding those actions from the actor loss avoids directly reinforcing or imitating the adversary's behavior and preserves the standard PPO sampling setup. Their consequences still influence the advantages of the online player's earlier actions.

The combined online loss can retain its standard form:

$$
L = L_\pi + c_V L_V - c_H H_{\text{online}}
$$

where entropy regularization is also evaluated only on online-agent samples.

## References

- [Proximal Policy Optimization Algorithms (Schulman et al., 2017)](https://arxiv.org/abs/1707.06347) — standard PPO actor objective.
- [High-Dimensional Continuous Control Using Generalized Advantage Estimation (Schulman et al., 2015)](https://arxiv.org/abs/1506.02438) — standard GAE; the signed recursion above is the proposed zero-sum adaptation for Pool.
