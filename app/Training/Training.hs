module Training.Training where

import Game
import Training.Events
import Training.Data

data Transition = Transition {
    state :: GameState,
    action :: Action,
    reward :: Double,
    next_state :: GameState
    -- maybe need some more?
}


getReward :: GameState -> GameState -> PlayerTurn -> Int
getReward old_state new_state turn
    | gameResult new_state turn == win = 1000
    | gameResult new_state turn == loss = -1000
    | otherwise = (50 * match) + (-10 * non_match) + scratch_penalty
        where
            match           = matchingBallsPocketed       old_state new_state
            non_match       = nonMatchingBallsPocketed    old_state new_state
            scratch_penalty = if scratch new_state then -100 else 0