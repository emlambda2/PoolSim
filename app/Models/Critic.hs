{-# LANGUAGE DeriveGeneric #-}
{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Models.Critic where

import Game
import Torch
import GHC.Generics
import Models.Encoding

-- The critic estimates expected return from the
-- perspective of the current player, regardless of
-- whether that player is Online or Adversary.

data Critic = Critic {
    criticLayer1 :: Linear,
    criticLayer2 :: Linear
} deriving (Generic, Parameterized)

data CriticSpec = CriticSpec {
    criticInputSize :: Int,
    criticHiddenSize :: Int
} deriving (Show, Eq)

--- Initialization ---

defaultCriticSpec :: CriticSpec
defaultCriticSpec = CriticSpec 51 128

instance Randomizable CriticSpec Critic
    where
        sample (CriticSpec inSize hiddenSize) =
            Critic
                <$> sample (LinearSpec inSize hiddenSize)
                <*> sample (LinearSpec hiddenSize 1)

--- Forward Propogation ---
criticForward :: Critic -> Tensor -> Tensor
criticForward (Critic l1 l2) =
    linear l2 .
    relu .
    linear l1

predictValue :: Critic -> GameState -> Float
predictValue critic state =
    asValue $ squeezeAll $ criticForward critic $ encodeState state

predictValues :: Critic -> [GameState] -> Tensor
predictValues critic = 
    criticForward critic . stack (Dim 0) . map encodeState

--- Loss Calculation ---

criticLoss :: Critic -> Tensor -> Tensor -> Tensor
criticLoss critic states targets =
    mseLoss targets (criticForward critic states)