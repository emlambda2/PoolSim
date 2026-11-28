-- Everything that is needed for the training to interface with the
-- environment should go in this file, and nothing else.
module Environment.Interface where

import Game

initialState :: GameState
initialState = Game.initialState
step :: GameState -> Action -> GameState
step = undefined
isTerminal :: GameState -> Bool
isTerminal = undefined
validAction :: GameState -> Action -> Bool --just making sure we place cue ball
                                            -- when applicable and shoot cue ball
                                            -- when applicable
validAction = undefined
tableWidth :: Float
tableWidth = 600
tableHeight :: Float
tableHeight = 300
