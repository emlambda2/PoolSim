-- Helper file that converts states and actions to/from tensors for hasktorch
-- models to use

{-# OPTIONS_GHC -Wall #-}

module Models.Encoding where

import Game
import Torch
import Physics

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
        ballsX = 
            map fst $ ballPositions $ balls state
        ballsY = 
            map snd $ ballPositions $ balls state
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
decodeAction = undefined

encodeAction :: Action -> Tensor
encodeAction = undefined


--- Helper Functions ---

ballPositions :: Balls -> [(Float,Float)]
ballPositions = map norm . rawBallPositions
    where
        norm (x,y) = 
            (removeNegative x, removeNegative y)
        removeNegative v = 
            if v < 0 then 0.0 else v

ballsPresent :: Balls -> [Bool]
ballsPresent = map ((>= 0) . fst) . rawBallPositions

rawBallPositions :: Balls -> [(Float,Float)]
rawBallPositions = 
    map (\(Ball (Vector x y) _ _) -> (x,y))
