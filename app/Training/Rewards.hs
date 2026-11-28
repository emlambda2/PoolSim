module Training.Rewards where

import Game
import Training.Events

getReward :: GameState -> GameState -> Int
getReward old new =
    50 * matchingBallsPocketed old new
    - 10 * nonMatchingBallsPocketed old new
    - 100 * fromEnum (scratch old new)
    + 1000 * gameResult new (currentPlayer old)
    - 5 * (1 - fromEnum (ballInHand old))