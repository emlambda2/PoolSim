module Models.Critic where

-- Training Strategy:

-- Run online vs adversarial model
-- update adversarial model to match actor
    -- if more than max PPO updates OR
        -- more than min PPO updates and above win threshold

-- Possible Improvement: Have online choose between
    -- recent adversary and older adversaries
    -- by some distribution in order to ensure
    -- new strategies work against older ones too