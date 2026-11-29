module Training.Rollout.RolloutCollection where

import Models.Actor
import Models.Critic

import Training.Config
import Training.Data

import Training.Rollout.Data
import Training.Rollout.InitializeGame
import Training.Rollout.EnvironmentInteraction
import Training.Adversary

import qualified Environment.Interface as Env
import Game (PhysicsMode(FastPhysics, PrecisePhysics))

collectRollout ::
    TrainingConfig ->
    Int -> -- Number of completed PPO updates
    Actor ->
    OpponentPool ->
    Critic ->
    RolloutCursor ->
    IO RolloutResult

collectRollout config ppoUpdates online adversaryPool critic cursor =
    go (rollout_buffer_size config) [] cursor []
    where
        physicsMode = physicsModeForUpdate config ppoUpdates

        go ::
            Int ->
            RolloutBuffer ->
            RolloutCursor ->
            [(OpponentSource, Result)] ->
            IO RolloutResult

        go remainingBuffer currentBuffer currentCursor currentResults
            | remainingBuffer <= 0 =
                let results = reverse currentResults
                in
                    pure RolloutResult {
                        rolloutBuffer = reverse currentBuffer,
                        finalCursor = currentCursor,

                        completedGames = map snd results,

                        currentAdversaryGames = 
                            [r | (CurrentAdversary _, r) <- results],
                        
                        historicalAdversaryGames =
                            [r | (HistoricalAdversary _, r) <- results]

                    }

            | otherwise = do

                -- initialize a new episode if necessary
                activeCursor <-
                    if Env.isTerminal (currentState currentCursor)
                    then startEpisode config
                        (episodeNumber currentCursor + 1)
                    else pure currentCursor 

                opponent <- case currentOpponent activeCursor of
                    Just selected -> pure selected
                    Nothing -> selectOpponent config adversaryPool

                let episodeCursor = activeCursor {currentOpponent = Just opponent}
                -- collect experiences from the active game
                (trajectory, nextCursor) <- collectTrajectory
                    physicsMode
                    online
                    (opponentActor opponent)
                    critic
                    remainingBuffer
                   episodeCursor

                -- record the game result if it terminated
                let
                    newResults
                        | Env.isTerminal (currentState nextCursor) =
                            (opponentSource opponent, rolloutGameResult nextCursor)
                            : currentResults
                        | otherwise = currentResults

                -- continue filling the rollout buffer
                go
                    (remainingBuffer - length trajectory)
                    (trajectory : currentBuffer)
                    nextCursor
                    newResults

-- helper to determine correct physics --
physicsModeForUpdate :: TrainingConfig -> Int -> PhysicsMode
physicsModeForUpdate config ppoUpdates
    | ppoUpdates < fast_physics_updates config =
        FastPhysics
    | otherwise =
        PrecisePhysics