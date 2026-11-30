module Training.Rollout.EnvironmentInteraction where

import Game
import Models.Actor
import Models.Critic

import Training.Data
import Training.Events

import Training.Rollout.Data
import Training.Rollout.PolicySelection
import Training.Rollout.PerspectiveValues

import qualified Environment.Interface as Env

stepEnvironment ::
    PhysicsMode ->
    Time ->
    GameState ->
    Action ->
    IO GameState

stepEnvironment mode m state action =
    pure (takeTurnWith mode m state action)


collectTransition ::
    PhysicsMode ->
    Time -> -- Physics timestep
    Actor -> -- Online actor
    Actor -> -- Adversarial actor
    Critic ->
    PlayerAssignment ->
    GameState ->
    IO Transition

collectTransition mode m online adversary critic assignment state = do
    let 
        source = getPolicySource assignment state
        actor = selectActor online adversary source
    
    sampled <- sampleAction actor state
    nextState <- stepEnvironment mode m state (executedAction sampled)

    let 
        r = rolloutReward assignment state nextState
        v = rolloutValue critic assignment state
        v'= rolloutValue critic assignment nextState
        done = Env.isTerminal nextState
        -- construct transition using the computed values
        -- store both raw and executed actions
    pure Transition {
        state = state,
        action = executedAction sampled,
        raw_action = rawAction sampled,
        next_state = nextState,
        reward = r,
        terminal = done,
        acting_player = currentPlayer state,
        policy_source = source,
        player_assignment = assignment,
        oldLogProb = sampledLogProb sampled,
        valueEstimate = v,
        nextValueEstimate = v'
    }



collectTrajectory ::
    PhysicsMode ->
    Time ->
    Actor ->
    Actor ->
    Critic ->
    Int -> -- Remaining transition budget
    RolloutCursor ->
    IO (Trajectory, RolloutCursor)

collectTrajectory mode m online adversary critic maxTransitions cursor =
    go maxTransitions cursor []
    where
        go ::
            Int ->
            RolloutCursor ->
            Trajectory ->
            IO (Trajectory, RolloutCursor)

        go remaining cursor acc
            | remaining <= 0 =
                return (reverse acc,cursor)

            | Env.isTerminal (currentState cursor) =
                return (reverse acc,cursor)

            | otherwise = do
                tr <- collectTransition
                    mode
                    m
                    online
                    adversary
                    critic
                    (currentAssignment cursor)
                    (currentState cursor)
                go 
                    (remaining - 1) 
                    (cursor {currentState = next_state tr})
                    (tr : acc)


rolloutGameResult ::
    RolloutCursor ->
    Result

rolloutGameResult cursor =
    gameResult
        (currentState cursor)
        (online_player (currentAssignment cursor))
