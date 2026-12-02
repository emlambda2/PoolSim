module Training.PPO where

import Control.Monad (foldM)
import System.Random (StdGen)
import qualified Torch as T
import qualified Torch.Optim as Optim

import Training.Data
import Training.Config
import Training.Advantage (gAE)
import Models.Actor
import Models.Critic
import Models.Encoding (encodeState)

import Control.Monad (foldM)
import System.Random (StdGen, randomR)
import qualified Torch as T
import qualified Torch.Optim as Optim

import Training.Data
import Training.Config
import Training.Advantage (gAE)
import Models.Actor
import Models.Critic
import Models.Encoding (encodeState)

calculateTrainingSamples :: TrainingConfig -> RolloutBuffer -> [TrainingSample]
calculateTrainingSamples config = concatMap makeSamples
    where
        makeSamples trajectory =
            let (advantages, returns) = gAE config trajectory
            in zipWith3 TrainingSample trajectory advantages returns

actorSamples :: [TrainingSample] -> [TrainingSample]
actorSamples = filter ((== Online) . policy_source . transition)

ppoUpdate :: TrainingConfig -> Actor -> Critic -> Optim.Adam -> Optim.Adam -> StdGen -> RolloutBuffer -> IO (Actor, Critic, Optim.Adam, Optim.Adam, StdGen)
ppoUpdate config actor critic actorOpt criticOpt rng buffer = do
    let samples = calculateTrainingSamples config buffer
        policyData = normalizeAdvantages (actorSamples samples)
        valueData = samples

    (a, c, ao, co, rng') <- foldM (updateEpoch policyData valueData) (actor, critic, actorOpt, criticOpt, rng) [1 .. ppo_epochs config]

    pure (a, c, ao, co, rng')

    where
        updateEpoch policyData valueData (a, c, ao, co, gen) _ = do
            let 
                (shuffledPolicy, gen') =
                    shuffleSamples gen policyData
                (shuffledValues, gen'') =
                    shuffleSamples gen' valueData
                shooting = filter ((== Shooting) . getActionKind . state . transition) shuffledPolicy
                placement = filter ((== Placement) . getActionKind . state . transition) shuffledPolicy

                actorBatches = [(Shooting, chunksOf (minibatch_size config) shooting), (Placement, chunksOf (minibatch_size config) placement)]
                valueBatches = chunksOf (minibatch_size config) shuffledValues

            (a', ao') <- foldM (\acc (kind, batches) ->
                        foldM (\acc' batch -> updateActorBatch config kind batch acc') acc batches)
                        (a, ao)
                        actorBatches

            (c', co') <-foldM (updateCriticBatch config) (c, co) valueBatches

            pure (a', c', ao', co', gen'')


updateActorBatch :: TrainingConfig -> ActionKind -> [TrainingSample] -> (Actor, Optim.Adam) -> IO (Actor, Optim.Adam)
updateActorBatch config kind samples (actor, optimizer) = do
    let states = T.stack (T.Dim 0) (map (encodeState . state . transition) samples)
        actions = T.stack (T.Dim 0) (map (T.asTensor . toList . raw_action . transition) samples)
        oldLogProbs = T.asTensor (map (oldLogProb . transition) samples)
        advantages = T.asTensor (map advantage samples)
        loss = actorLoss config actor kind states actions oldLogProbs advantages

    Optim.runStep actor optimizer loss (T.asTensor (actor_lr config))
    where
        toList (x, y) = [x, y]

updateCriticBatch :: TrainingConfig -> (Critic, Optim.Adam) -> [TrainingSample] -> IO (Critic, Optim.Adam)
updateCriticBatch config (critic, optimizer) samples = do
    let states = T.stack (T.Dim 0) (map (encodeState . state . transition) samples)
        targets = T.stack (T.Dim 0) (map (T.asTensor . (:[]) . criticTarget) samples)
        loss = criticLoss critic states targets

    Optim.runStep critic optimizer loss (T.asTensor (critic_lr config))

criticTarget :: TrainingSample -> Float
criticTarget s =
    case policy_source (transition s) of
        Online -> valueTarget s
        Adversary -> negate (valueTarget s)

--recursively shuffle samples using rng
shuffleSamples :: StdGen -> [a] -> ([a], StdGen)
shuffleSamples rng [] = ([], rng)
shuffleSamples rng xs =
    let (idx, rng') = randomR (0, length xs - 1) rng
    in case splitAt idx xs of
        (before, selected : after) ->
            let remaining = before ++ after
                (shuffled, rng'') = shuffleSamples rng' remaining
            in (selected : shuffled, rng'')

        (_, []) ->
            error "shuffleSamples: index out of bounds"


chunksOf :: Int -> [a] -> [[a]]
chunksOf n xs
    | n <= 0 = error "batch size must be positive"
    | null xs = []
    | otherwise =
        let (batch, rest) = splitAt n xs
        in batch : chunksOf n rest

normalizeAdvantages :: [TrainingSample] -> [TrainingSample]
normalizeAdvantages [] = []
normalizeAdvantages [s] = [s]
normalizeAdvantages samples =
    let
        advantages = map advantage samples
        n = fromIntegral (length advantages)
        mean = sum advantages / n
        variance =
            sum (map (\a -> (a - mean) * (a - mean)) advantages) / n
        stdDev = sqrt variance
        normalize a = (a - mean) / (stdDev + 1e-8)
    in
        map (\s -> s {advantage = normalize (advantage s)}) samples