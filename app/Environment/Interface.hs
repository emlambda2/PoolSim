-- Everything that is needed for the training to interface with the
-- environment should go in this file, and nothing else.
Module Interface where

import Game

initialState :: GameState
step :: GameState -> Action -> GameState
isTerminal :: GameState -> Bool
validAction :: GameState -> Action -> Bool --just making sure we place cue ball
                                            -- when applicable and shoot cue ball
                                            -- when applicable