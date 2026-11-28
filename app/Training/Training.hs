module Training.Training where

import Game


data Transition = Transition {
    state :: GameState,
    action :: Action,
    reward :: Double,
    next_state :: GameState
    -- maybe need some more?
}