

```
Initialize target actor
Initialize target critic
Initialize adversarial actor

games_since_update = 0
target_wins = 0
max_turns = 10

For each iteration:

    D = trajectory buffer

    old_policy = target_policy
    old_critic = target_critic

    # trajectory generation

    For game in batch:

        reset environment
        randomize starting player

        trajectory = []
        turns = 0

        While (turns < max_turns) && not isTerminal:

            If target turn:
                a ~ old_policy(a | s)
                s' = step game a
                r = getReward game s'

                trajectory.append([s, a, r, s', log old_policy(a | s), TARGET, terminal])

            Else:
                a ~ adversary_policy(a | s)
                s' = step game a
                r = -getReward game s'

                trajectory.append([s, a, r, s', log adv_policy(a | s), ADVERSARY, terminal])
            turns += 1

        Record terminal reward and game outcome

        D.append(trajectory)

        games_since_update += 1

        If winner == TARGET:
            target_wins += 1


    # advantage/value calculation

    For trajectory in D:

        For transition t in trajectory:

            Calculate advantage A_t (GAE or n-step)
            Calculate value target V_target_t

            t = t.append(A_t, V_target_t) (update the transition)

    # ppo optimization

    For epoch in K:

        For each minibatch in D:

            ratio = new_policy(a | s) / old_policy(a | s)

            Calculate clipped surrogate objective J
            Calculate entropy H using new_policy

            L_policy = J - beta*H

            Calculate predicted values using new critic (V)

            L_value = MSE(V, V_target_t)

            Update actor parameters using L_policy
            Update critic parameters using L_value


    # adversary update

    If games_since_update >= opponent_min_games and target_wins / games_since_update >= opponent_winrate_threshold:

        adversary_policy = target_policy

        games_since_update = 0
        target_wins = 0

    Else if games_since_update >= opponent_max_games:

        adversary_policy = target_policy

        games_since_update = 0
        target_wins = 0
```
