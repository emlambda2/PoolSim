module Training.Logging where

import Training.Config
import Training.Rollout.Data
import Training.Rollout.RolloutCollection (physicsModeForUpdate)
import Control.Monad (when)
import Text.Printf (printf)

data ProgressSnapshot = ProgressSnapshot {
    progressUpdates :: Int,
    progressAdversaryVersion :: Int,
    progressAdversarySource :: Int,
    progressUpdatesSinceAdversary :: Int,
    progressWinrate :: Float,
    progressWindowSize :: Int,
    progressCheckpointCount :: Int
}

logProgress ::
    TrainingConfig ->
    RolloutResult ->
    ProgressSnapshot ->
    ProgressSnapshot ->
    IO ()

logProgress c result before after = do

    putStrLn $ "PPO Update: "
        ++ show (progressUpdates after)
        ++ "/" ++ show (total_ppo_updates c)

    putStrLn $ "Completed Games: "
        ++ show (length games)

    putStrLn $ "Wins: " ++ show (wins games)
        ++ " | Losses: " ++ show (losses games)

    putStrLn $ "Designated Adversary: "
        ++ show (wins currentGames) ++ " wins, "
        ++ show (losses currentGames) ++ " losses"

    putStrLn $ "Historical Adversaries: "
        ++ show (wins historicalGames) ++ " wins, "
        ++ show (losses historicalGames) ++ " losses"

    if progressWindowSize before == 0
        then putStrLn "Rolling Winrate: N/A"
        else printf "Rolling Winrate: %.2f%% (%d games)\n"
            (100 * progressWinrate before)
            (progressWindowSize before)

    putStrLn $ "Adversary Version: "
        ++ show (progressAdversaryVersion before)

    putStrLn $ "Adversary Source Update: "
        ++ show (progressAdversarySource before)

    putStrLn $ "Updates Since Replacement: "
        ++ show (progressUpdatesSinceAdversary before)

    putStrLn $ "Physics Mode: "
        ++ show previousPhysics

    when adversaryChanged $
        putStrLn $ "Adversary updated to version "
            ++ show (progressAdversaryVersion after)

    when physicsChanged $
        putStrLn $ "Physics mode changed to "
            ++ show nextPhysics

    when checkpointSaved $
        putStrLn "Model checkpoint saved"

    putStrLn ""

    where
        games = completedGames result
        currentGames = currentAdversaryGames result
        historicalGames = historicalAdversaryGames result

        wins = length . filter (== 1)
        losses = length . filter (== (-1))

        adversaryChanged =
            progressAdversaryVersion before
            /= progressAdversaryVersion after

        previousPhysics =
            physicsModeForUpdate c (progressUpdates before - 1)

        nextPhysics =
            physicsModeForUpdate c (progressUpdates after)

        physicsChanged =
            previousPhysics /= nextPhysics
            && progressUpdates after < total_ppo_updates c

        checkpointSaved =
            progressCheckpointCount after
            > progressCheckpointCount before