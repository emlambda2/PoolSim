{-# LANGUAGE DeriveGeneric #-}
{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Models.Actor where

import Game
import Torch
import GHC.Generics (Generic)
import Models.Encoding
import Training.Config
import Training.Data (Transition(state))

--- Model data types ---

data Actor = Actor {
        actorHiddenLayer :: Linear,
        actorShootHead   :: Linear,
        actorPlaceHead   :: Linear
    }
    deriving (Generic, Parameterized)

data ActorSpec = ActorSpec {
        actorInputSize  :: Int,
        actorHiddenSize :: Int,
        actorOutSize :: Int
    }
    deriving (Show, Eq)

data ActionKind
    = Shooting
    | Placement
    deriving (Show, Eq)

data GaussianParams = GaussianParams {
        means   :: Tensor,
        logStds :: Tensor
    }

data SampledAction = SampledAction {
        rawAction      :: (Float, Float),
        executedAction :: Action,
        sampledLogProb :: Float
    }


--- Initialization ---

defaultActorSpec :: ActorSpec
defaultActorSpec = ActorSpec 51 128 4

instance Randomizable ActorSpec Actor where
    sample (ActorSpec inSize hiddenSize outSize) =
        Actor
            <$> sample (LinearSpec inSize hiddenSize)
            <*> sample (LinearSpec hiddenSize outSize)
            <*> sample (LinearSpec hiddenSize outSize)


--- Forward propagation ---

getActionKind :: GameState -> ActionKind
getActionKind state
    | ballInHand state = Placement
    | otherwise = Shooting

actorForward :: Actor -> ActionKind -> Tensor -> GaussianParams
actorForward (Actor hidden outShoot outPlace) typeAction =
    decodeDistribution . forwardPass
    where
        forwardPass
            | Shooting <- typeAction =
                linear outShoot .
                relu .
                linear hidden
            | otherwise =
                linear outPlace .
                relu .
                linear hidden


decodeDistribution :: Tensor -> GaussianParams
decodeDistribution t = GaussianParams (mns t) (lgstdevs t)
    where
        lastDim = length (shape t) - 1 -- Need to support minibatches
        mns = sliceDim lastDim 0 2 1 -- Gets first two
        lgstdevs = sliceDim lastDim 2 4 1 -- Gets last two

predictDistribution :: Actor -> GameState -> GaussianParams
predictDistribution actor state =
    actorForward actor (getActionKind state) (encodeState state) 


--- Action sampling ---

sampleGaussian :: GaussianParams -> IO Tensor
sampleGaussian (GaussianParams mu logStd) = do
    noise <- randnIO' (shape mu)
    let std = exp logStd
    return (mu + std * noise)

toEnvironmentAction :: GameState -> Tensor -> Action
toEnvironmentAction state action = let [x,y] = asValue action :: [Float]
    in if ballInHand state
        then PlaceCueBall (x, y) 
        else Shoot (x, y)

sampleAction :: Actor -> GameState -> IO SampledAction
sampleAction actor state = do
    let distribution = predictDistribution actor state

    sampled <- sampleGaussian distribution

    let [x,y] = asValue sampled :: [Float]
        action = toEnvironmentAction state sampled
        logProb = gaussianLogProb distribution sampled

    logProbVal <- pure (asValue logProb :: Float)

    return SampledAction
        {rawAction = (x, y), executedAction = action, sampledLogProb = logProbVal}


--- Distribution calculations ---

gaussianLogProb :: GaussianParams -> Tensor -> Tensor
gaussianLogProb (GaussianParams mu logStd) x = undefined -- todo

gaussianEntropy :: GaussianParams -> Tensor
gaussianEntropy (GaussianParams _ logStd) =
     let c = 0.5 * log (2 * pi * exp 1)
     h = logStd + F.asTensor (realToFrac c :: Float)
     in F.sumDim (F.Dim 1) F.Float h -- i think the shapes here work out but i havent tested yet


--- Loss calculation ---

actorLoss :: TrainingConfig
          -> Actor
          -> ActionKind
          -> Tensor -- Encoded states
          -> Tensor -- Raw sampled actions
          -> Tensor -- Old log probabilities
          -> Tensor -- Advantages
          -> Tensor -- Scalar loss
actorLoss = undefined
