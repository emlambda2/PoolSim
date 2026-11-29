-- Everything that is needed for the training to interface with the
-- environment should go in this file, and nothing else.
module Environment.Interface where

import Game

initialState :: GameState
initialState = Game.initialState
step :: GameState -> Action -> GameState
step = takeTurn
isTerminal :: GameState -> Bool
isTerminal state = gameOver (Game.gameDone state)
validAction :: GameState -> Action -> Bool --just making sure we place cue ball
                                            -- when applicable and shoot cue ball
                                            -- when applicable
validAction state (PlaceCueBall _) = ballInHand state
validAction state (Shoot _) = not (ballInHand state)
tableWidth :: Float
tableWidth = 600
tableHeight :: Float
tableHeight = 300
ballRadius :: Float
ballRadius = 20
maxBallVel :: Float
maxBallVel = 600