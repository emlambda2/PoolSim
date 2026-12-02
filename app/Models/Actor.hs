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
import qualified Environment.Interface as Env
import Torch.Distributions.Distribution (Distribution(entropy))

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
    let std = Torch.exp logStd
    return (mu + std * noise)

toEnvironmentAction :: GameState -> Tensor -> Action
toEnvironmentAction state action = 
    let [x,y] = asValue action :: [Float]
        maxVal = (maximum [Env.tableWidth,Env.tableHeight,Env.maxBallVel])
        clippedX = Prelude.max (-maxVal) (Prelude.min x maxVal)
        clippedY = Prelude.max (-maxVal) (Prelude.min y maxVal)
        scaledX = Prelude.tanh clippedX * (Env.tableWidth - Env.ballRadius)
        scaledY = Prelude.tanh clippedY * (Env.tableHeight - Env.ballRadius)
        magnitude = Prelude.sqrt (clippedX*clippedX + clippedY*clippedY)
        shootScale
            | magnitude == 0 = 0
            | otherwise = 
                Env.maxBallVel * Prelude.tanh magnitude / magnitude
        shootX = shootScale * clippedX
        shootY = shootScale * clippedY
    in if ballInHand state
        then PlaceCueBall (scaledX, scaledY) 
        else Shoot (shootX, shootY)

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
gaussianLogProb (GaussianParams mns logStds) x =
    sumDim (Dim lastDim) RemoveDim (dtype x)
        (scaled_dist x + lgStdDev + c)
    where
        lastDim = length (shape x) - 1
        stdevs = Torch.exp logStds
        c = mulScalar (-0.5::Float) (asTensor(Prelude.log (2*pi::Float)))
        lgStdDev = mulScalar (-1::Float) logStds
        norm_dist x = (x - mns) / stdevs
        scaled_dist x = 
            mulScalar 
                (-0.5::Float) 
                (norm_dist x * norm_dist x)

gaussianEntropy :: GaussianParams -> Tensor
gaussianEntropy (GaussianParams _ logStds) =
    sumDim (Dim lastDim) RemoveDim (dtype logStds)
        (logStds + asTensor c)
    where
        lastDim = length (shape logStds) - 1
        c = 0.5 * Prelude.log((2::Float) * (pi::Float) * Prelude.exp 1)



--- Loss calculation ---

actorLoss :: TrainingConfig
          -> Actor
          -> ActionKind
          -> Tensor -- Encoded states
          -> Tensor -- Raw sampled actions
          -> Tensor -- Old log probabilities
          -> Tensor -- Advantages
          -> Tensor -- Scalar loss
actorLoss
    config
    actor
    actionType
    states
    actions
    oldLogProbs
    advantages
    = connectUnusedHead actor actionType $ 
    negate (Torch.mean surrogate_objective)
        - Torch.mean entropy_bonus
    where
        distribution = 
            actorForward actor actionType states
        newLogProbs = 
            gaussianLogProb distribution actions
        prob_ratio = 
            Torch.exp $ 
            newLogProbs
            - oldLogProbs
        eps = 
            realToFrac (epsilon config) :: Float
        clipped_ratio =
            Torch.clamp (1 - eps) (1 + eps) prob_ratio
        clipped_objective =
            clipped_ratio * advantages
        unclipped_objective =
            prob_ratio * advantages
        surrogate_objective =
            fst $ minDim (Dim 0) RemoveDim $
                stack (Dim 0)
                    [unclipped_objective, clipped_objective]
        entropy_bonus =
            mulScalar 
            (Training.Config.entrpy config) 
            (gaussianEntropy distribution)


--- Helper function ---
-- Adds unused output layer as a dependency to the loss
-- so that hasktorch can generate the gradient for these
-- weights in a way that results in the loss being 0 for
-- the irrelevant action

connectUnusedHead :: Actor -> ActionKind -> Tensor -> Tensor
connectUnusedHead actor kind loss =
    loss + mulScalar (0 :: Float) unusedSum
    where
        unusedHead = case kind of
            Shooting  -> actorPlaceHead actor
            Placement -> actorShootHead actor

        unusedSum = Prelude.sum $
            map (sumAll . toDependent) $
            flattenParameters unusedHead