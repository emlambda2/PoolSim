module Main where

import Training.Config
import Training.Training

import System.Environment (getArgs, lookupEnv)
import Text.Read (readMaybe)

main :: IO ()
main = do
    args <- getArgs

    case args of
        [seedString] ->
            case readMaybe seedString of
                Just experimentSeed -> runExperiment experimentSeed
                Nothing -> putStrLn "Invalid seed. Expected an integer."

        _ -> putStrLn "Usage: poolSim <seed>"


runExperiment :: Int -> IO ()
runExperiment experimentSeed = do
    runId <- lookupEnv "POOLSIM_RUN_ID"
    let runSuffix = maybe "run" id runId
    let config = defaultConfig {
        rollout_buffer_size = 1000,
        minibatch_size = 100,
        ppo_epochs = 4,

        actor_lr = 0.0003,
        critic_lr = 0.001,

        gamma = 1.0,
        lambda = 0.95,
        epsilon = 0.2,
        entrpy = 0.01,
        advantage_estimator = GAE 0.95,

        initial_penalty = 0.1,
        penalty_increment = 0.1,
        penalty_update_interval = 100,

        total_ppo_updates = 1200,

        fast_physics_updates = 0,

        opponent_min_ppo_updates = 10,
        opponent_max_ppo_updates = 200,
        opponent_winrate_threshold = 0.75,
        winrate_window = 100,

        seed = experimentSeed,
        checkpoint_directory = "outputs/seed-" ++ show experimentSeed ++ "-" ++ runSuffix
    }

    finalState <- train config

    putStrLn "Training completed."
    putStrLn ("Seed: " ++ show experimentSeed)
    putStrLn ("Completed updates: " ++ show (completedUpdates finalState))
