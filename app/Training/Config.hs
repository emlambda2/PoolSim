-- This file contains all the hyper-parameters
-- and configurable values for the experiment

module Training.Config where

gamma :: Double
gamma = 1.0

lambda :: Double
lambda = 0.95

epsilon :: Double
epsilon = 0.2

actor_lr :: Double
actor_lr = 0.001

critic_lr :: Double
critic_lr = 0.001

entropy :: Double
entropy = 0.01

rollout_length :: Int
rollout_length = 10

minibatch_size :: Int
minibatch_size = 100

epochs :: Int
epochs = 10000

opponent_max_ppo_updates :: Int
opponent_max_ppo_updates = 100

opponent_min_ppo_updates :: Int
opponent_min_ppo_updates = 10

oppenent_winrate_threshold :: Double
opponent_winrate_threshold = 0.75