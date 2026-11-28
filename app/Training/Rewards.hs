module Training.Rewards where

import Game
import Training.Events
import Environment.Interface

getReward :: GameState -> GameState -> Float
getReward old new = (/1000) $ fromIntegral $
    50 * matchingBallsPocketed old new
    - 10 * nonMatchingBallsPocketed old new
    - 100 * fromEnum (scratch old new)
    + 1000 * gameResult new (currentPlayer old)
    - 5 * fromEnum (not (ballInHand old) && not (isTerminal new))