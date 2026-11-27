-- Helper file that converts states and actions to/from tensors for hasktorch
-- models to use
module Models.Encoding where

import Game
import Torch
import Physics
import Environment.Interface

encodeState :: GameState -> Tensor
encodeState state = 
    asTensor $ concat 
        [ballsX,
        ballsY,
        ballsOnTable,
        ballHand,
        playerTeam,
        playerTurn]
    where
        positions =
            ballPositions $ balls state
        ballsX = 
            map fst positions
        ballsY = 
            map snd positions
        ballsOnTable = 
            map 
                (\x -> if x then 1.0 else 0.0) 
                (ballsPresent (balls state))
        ballHand = 
            if ballInHand state 
            then [1::Float] 
            else [0::Float]
        playerTeam 
            | Just pg <- playerGroups state = signFromBallGroup (pg !! currentPlayer state) :: [Float]
            | otherwise = [0::Float]
        signFromBallGroup bg =
            case bg of
                Solids -> [1::Float]
                Stripes -> [-1::Float]
        playerTurn = 
            [(fromIntegral $ currentPlayer state)::Float]
        


decodeAction :: GameState -> Tensor -> Action
decodeAction state xs
    | [x,y] <- asValue xs = 
        if ballInHand state
        then
            PlaceCueBall (x,y)
        else
            Shoot (x,y)
    | otherwise = 
        error "decodeAction: expected 2 values in input tensor"
        

encodeAction :: Action -> Tensor
encodeAction (Shoot (x,y)) = asTensor [x,y]
encodeAction (PlaceCueBall (x,y)) = asTensor [x,y]


--- Helper Functions ---

ballPositions :: Balls -> [(Float,Float)]
ballPositions = map norm . rawBallPositions
    where
        norm (x,y) = 
            ((removeNegative . (/tableWidth)) x, (removeNegative . (/tableHeight)) y)
        removeNegative v = 
            if v < 0 then 0.0 else v

ballsPresent :: Balls -> [Bool]
ballsPresent = map ((>= 0) . fst) . rawBallPositions

rawBallPositions :: Balls -> [(Float,Float)]
rawBallPositions = 
    map (\(Ball (Vector x y) _ _) -> (x,y))
