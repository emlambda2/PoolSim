-- This file describes useful events as functions
-- these functions may help with the training
-- process while not themselves being the main
-- training functions

module Training.Events where

import Game
import Training.Data
import Models.Encoding (ballsPresent)

-- functions ---
matchingBallsPocketed :: GameState -> GameState -> Int
matchingBallsPocketed old new
    | Nothing <- playerGroups new = 0
    | otherwise =
        length $ 
            filter 
            (\x -> (x >= start) && (x < start + 7)) 
            (newlyPocketed old new)
        where
            start
                | Just Stripes <- playerGroups new >>= Just . (!! currentPlayer old)
                    = 8
                | otherwise 
                    = 0

nonMatchingBallsPocketed :: GameState -> GameState -> Int
nonMatchingBallsPocketed old new
    | Nothing <- playerGroups new = 0
    | otherwise =
        length (objectBallsPocketed old new) -
        matchingBallsPocketed old new

scratch :: GameState -> GameState -> Bool
scratch old new = 15 `elem` newlyPocketed old new

gameResult :: GameState -> PlayerTurn -> Result
gameResult state player
    | not (gameOver state) = ongoing
    | Just w <- winner state =
        if w == player then win else loss
    | otherwise = error "Terminal game has no winner"


--- values ---
win :: Result
win = 1
ongoing :: Result
ongoing = 0
loss :: Result
loss = -1

--- Helper functions ---

newlyPocketed :: GameState -> GameState -> [Int]
newlyPocketed old new = 
    newTrue $
        zip
            [0..]
            (zip
                (ballsPresent (balls old))
                (ballsPresent (balls new)))
    where
        newTrue =
            foldr
                (\(idx,(b1,b2)) recur-> 
                    if b1 && not b2
                    then idx : recur
                    else recur)
                []

objectBallsPocketed :: GameState -> GameState -> [Int]
objectBallsPocketed old new =
    filter (\x -> x /= 7 && x/= 15)
        (newlyPocketed old new)
