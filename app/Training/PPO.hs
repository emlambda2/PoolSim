module Training.PPO where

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
        policyData = actorSamples samples
        valueData = samples

        shooting = filter ((== Shooting) . getActionKind . state . transition) policyData
        placement = filter ((== Placement) . getActionKind . state . transition) policyData

        actorBatches = [(Shooting, chunksOf (minibatch_size config) shooting), (Placement, chunksOf (minibatch_size config) placement)]
        valueBatches = chunksOf (minibatch_size config) valueData

    (a, c, ao, co) <- foldM (updateEpoch actorBatches valueBatches) (actor, critic, actorOpt, criticOpt) [1 .. ppo_epochs config]

    pure (a, c, ao, co, rng)

    where
        updateEpoch actorBatches valueBatches (a, c, ao, co) _ = do
            (a', ao') <- foldM (\acc (kind, batches) ->
                        foldM (\acc' batch -> updateActorBatch config kind batch acc') acc batches)
                        (a, ao)
                        actorBatches

            (c', co') <-foldM (updateCriticBatch config) (c, co) valueBatches

            pure (a', c', ao', co')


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


chunksOf :: Int -> [a] -> [[a]]
chunksOf n xs
    | n <= 0 = error "batch size must be positive"
    | null xs = []
    | otherwise =
        let (batch, rest) = splitAt n xs
        in batch : chunksOf n rest
