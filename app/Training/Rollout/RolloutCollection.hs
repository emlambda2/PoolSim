module Training.Rollout.RolloutCollection where

import Models.Actor
import Models.Critic

import Training.Config
import Training.Data

import Training.Rollout.Data
import Training.Rollout.InitializeGame
import Training.Rollout.EnvironmentInteraction

import qualified Environment.Interface as Env
import Game (PhysicsMode(FastPhysics, PrecisePhysics))

collectRollout ::
    TrainingConfig ->
    Int -> -- Number of completed PPO updates
    Actor ->
    Actor ->
    Critic ->
    RolloutCursor ->
    IO RolloutResult

collectRollout config ppoUpdates online adversary critic cursor =
    go (rollout_buffer_size config) [] cursor []
    where
        physicsMode = physicsModeForUpdate config ppoUpdates

        go ::
            Int ->
            RolloutBuffer ->
            RolloutCursor ->
            [Result] ->
            IO RolloutResult

        go remainingBuffer currentBuffer currentCursor currentResults
            | remainingBuffer <= 0 =
                pure RolloutResult {
                    rolloutBuffer = reverse currentBuffer,
                    finalCursor = currentCursor,
                    completedGames = reverse currentResults
                }

            | otherwise = do

                -- initialize a new episode if necessary
                activeCursor <-
                    if Env.isTerminal (currentState currentCursor)
                    then startEpisode config
                        (episodeNumber currentCursor + 1)
                    else pure currentCursor

                -- collect experiences from the active game
                (trajectory, nextCursor) <- collectTrajectory
                    physicsMode
                    online
                    adversary
                    critic
                    remainingBuffer
                    activeCursor

                -- record the game result if it terminated
                let
                    newResults
                        | Env.isTerminal (currentState nextCursor) =
                            rolloutGameResult nextCursor : currentResults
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