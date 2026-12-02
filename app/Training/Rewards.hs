module Training.Rewards where

import Game
import Training.Events
import Environment.Interface
import Training.Config

getReward :: Float -> GameState -> GameState -> Float
getReward penalty old new =
    0.05 * fromIntegral (matchingBallsPocketed old new)
    - 0.01 * penalty * fromIntegral (nonMatchingBallsPocketed old new)
    - 0.10 * penalty * fromIntegral (fromEnum (scratch old new))
    + 1.00 * fromIntegral (gameResult new (currentPlayer old))

penaltyCoefficient :: TrainingConfig -> Int -> Float
penaltyCoefficient config updates =
    min 1.0 (initial_penalty config + increase)
    where
        intervals = updates `div` penalty_update_interval config
        increase = fromIntegral intervals * penalty_increment config