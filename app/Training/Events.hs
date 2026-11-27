-- This file describes useful events as functions
-- these functions may help with the training
-- process while not themselves being the main
-- training functions

module Training.Events where

import Game
import Training.Data

-- functions ---
--TODO
matchingBallsPocketed :: GameState -> GameState -> Int
matchingBallsPocketed = undefined

nonMatchingBallsPocketed :: GameState -> GameState -> Int
nonMatchingBallsPocketed = undefined

scratch :: GameState -> Bool
scratch = undefined

gameResult :: GameState -> PlayerTurn -> Result
gameResult = undefined


--- values ---
win :: Result
win = 1
ongoing :: Result
ongoing = 0
loss :: Result
loss = -1