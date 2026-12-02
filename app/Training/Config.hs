-- This file contains all the hyper-parameters
-- and configurable values for the experiment

module Training.Config where
import Training.Data (PlayerTurn)

data AdvantageEstimator
    = NStep Int
    | GAE Float
    deriving (Show, Eq)

data PlayerAssignmentStrategy
    = FixedPlayer PlayerTurn
    | Alternating
    | RandomAssignment
    deriving (Show, Eq)

data TrainingConfig = TrainingConfig {
    -- PPO hyperparameters
    gamma :: Float,
    lambda :: Float,
    epsilon :: Float,
    actor_lr :: Float,
    critic_lr :: Float,
    entrpy :: Float,
    -- Advantage Estimator
    advantage_estimator :: AdvantageEstimator,
    -- Penalty Reduction
    initial_penalty :: Float,
    penalty_increment :: Float,
    penalty_update_interval :: Int,
    -- Experience collection
    rollout_buffer_size :: Int,
    fast_physics_updates :: Int,
    -- Optimization
    minibatch_size :: Int,
    ppo_epochs :: Int,
    total_ppo_updates :: Int,
    seed :: Int,
    -- Adversarial model upgrades
    opponent_max_ppo_updates :: Int,
    opponent_min_ppo_updates :: Int,
    opponent_winrate_threshold :: Float,
    winrate_window :: Int,
    -- Model checkpointing
    model_checkpoint_interval :: Int,
    prob_historical_model :: Float,
    checkpoint_directory :: FilePath,
    -- Assignment Strategy
    player_assignment_strategy :: PlayerAssignmentStrategy 
} deriving (Eq, Show)

defaultConfig :: TrainingConfig
defaultConfig = TrainingConfig {
    gamma = 1.0,
    lambda = 0.95,
    epsilon = 0.2,
    actor_lr = 0.001,
    critic_lr = 0.001,
    entrpy = 0.01,

    advantage_estimator = GAE 0.95,

    initial_penalty = 0.1,
    penalty_increment = 0.1,
    penalty_update_interval = 100,

    rollout_buffer_size = 1000,
    fast_physics_updates = 7000,

    minibatch_size = 100,
    ppo_epochs = 4,
    total_ppo_updates = 10000,
    seed = 0,

    opponent_max_ppo_updates = 100,
    opponent_min_ppo_updates = 10,
    opponent_winrate_threshold = 0.75,
    winrate_window = 100,

    model_checkpoint_interval = 100,
    prob_historical_model = 0.2,
    checkpoint_directory = "checkpoints/run_default",
    
    player_assignment_strategy = Alternating
}
