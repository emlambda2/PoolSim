module Training.Training where

import Models.Actor
import Models.Critic

import Training.Config
import Training.Data
import Training.Rollout.Data
import Training.Rollout.InitializeGame
import Training.Rollout.RolloutCollection
import System.Random (StdGen, mkStdGen)
import Training.Checkpoint
import Training.Adversary
import Training.Logging

import qualified Environment.Interface as Env

-- To be implemented
import qualified Training.PPO as PPO

import Torch (sample, flattenParameters)
import qualified Torch.Optim as Optim

data TrainingState = TrainingState {
    onlineActor :: Actor,
    adversarialActor :: Actor,
    currentCritic :: Critic,

    actorOptimizer :: Optim.Adam,
    criticOptimizer :: Optim.Adam,

    completedUpdates :: Int,
    updatesSinceAdversary :: Int,

    adversaryVersion :: Int,
    recentResults :: [Result],
    historicalCheckpoints :: [ModelCheckpoint],
    adversarySourceUpdate :: Int,

    rolloutCursor :: RolloutCursor,

    shuffleGenerator :: StdGen
}

initializeTraining ::
    TrainingConfig ->
    IO TrainingState

initializeTraining config = do
    actor <- sample defaultActorSpec :: IO Actor
    critic <- sample defaultCriticSpec :: IO Critic

    cursor <- startEpisode config 0

    let
        actorOptim =
            Optim.mkAdam 0 0.9 0.999 (flattenParameters actor)

        criticOptim =
            Optim.mkAdam 0 0.9 0.999 (flattenParameters critic)

    pure TrainingState {
        onlineActor = actor,
        adversarialActor = actor,
        currentCritic = critic,
        actorOptimizer = actorOptim,
        criticOptimizer = criticOptim,
        completedUpdates = 0,
        updatesSinceAdversary = 0,
        adversaryVersion = 0,
        historicalCheckpoints = [],
        adversarySourceUpdate = 0,
        recentResults = [],
        rolloutCursor = cursor,
        shuffleGenerator = mkStdGen (seed config)
    }

calculateWinrate :: [Result] -> Float
calculateWinrate [] = 0
calculateWinrate results =
    fromIntegral (sum (map (`max` 0) results))
    / fromIntegral (length results)

updateStatistics ::
    TrainingConfig ->
    RolloutResult ->
    TrainingState ->
    TrainingState

updateStatistics config result s = s'
    where
        s' = s {
            completedUpdates =
                completedUpdates s + 1,
            updatesSinceAdversary =
                updatesSinceAdversary s + 1,
            recentResults =
                drop
                    (length prospectiveRecentResults - winrate_window config)
                    prospectiveRecentResults
        }
        prospectiveRecentResults = 
            recentResults s ++ currentAdversaryGames result



shouldUpdateAdversary ::
    TrainingConfig ->
    TrainingState ->
    Bool

shouldUpdateAdversary c s
    | updatesSinceAdversary s >= opponent_max_ppo_updates c
        = True
    | updatesSinceAdversary s < opponent_min_ppo_updates c
        = False
    | length (recentResults s) < winrate_window c
        = False
    | calculateWinrate (recentResults s) >= opponent_winrate_threshold c
        = True
    | otherwise
        = False

updateAdversary ::
    TrainingState ->
    TrainingState

updateAdversary s = s {
    adversarialActor = onlineActor s,
    updatesSinceAdversary = 0,
    recentResults = [],
    adversaryVersion = adversaryVersion s + 1,
    adversarySourceUpdate = completedUpdates s
}

handleCheckpoint ::
    TrainingConfig ->
    TrainingState ->
    IO TrainingState

handleCheckpoint config trainingState
    | shouldCheckpoint config (completedUpdates trainingState) = do
        checkpoint <- saveCheckpoint
            config
            (completedUpdates trainingState)
            (onlineActor trainingState)

        pure trainingState {
            historicalCheckpoints =
                checkpoint : historicalCheckpoints trainingState
        }

    | otherwise =
        pure trainingState

physicsChanged :: TrainingConfig -> TrainingState -> Bool

physicsChanged c s =
    n > 0 &&
    physicsModeForUpdate c (n - 1) /= physicsModeForUpdate c n
    where
        n = completedUpdates s

-- Checks if games need to be reset (advesarial update or physics change)
handleTrainingBoundary ::
    TrainingConfig ->
    TrainingState ->
    IO TrainingState

handleTrainingBoundary c s = do
    let doPhysicsUpdate = physicsChanged c s

    let physicsState = 
            if doPhysicsUpdate
            then s {recentResults = []}
            else s

    let doAdversaryUpdate = shouldUpdateAdversary c physicsState

    let adversaryState =
            if doAdversaryUpdate
            then updateAdversary physicsState
            else physicsState

    let cursor = 
            rolloutCursor adversaryState

    let restartGame =
            (doPhysicsUpdate || doAdversaryUpdate)
            &&
            not (Env.isTerminal (currentState cursor))

    cursor' <-
        if restartGame
        then startEpisode c (episodeNumber cursor + 1)
        else pure cursor

    pure adversaryState {
        rolloutCursor = cursor'
    }
        

progressSnapshot :: TrainingState -> ProgressSnapshot

progressSnapshot s = ProgressSnapshot {
    progressUpdates = completedUpdates s,
    progressAdversaryVersion = adversaryVersion s,
    progressAdversarySource = adversarySourceUpdate s,
    progressUpdatesSinceAdversary = updatesSinceAdversary s,
    progressWinrate = calculateWinrate (recentResults s),
    progressWindowSize = length (recentResults s),
    progressCheckpointCount = length (historicalCheckpoints s)
}


trainingIteration ::
    TrainingConfig ->
    TrainingState ->
    IO TrainingState

trainingIteration config trainingState = do

    -- Construct opponent pool
    let opponentPool = OpponentPool {
        designatedActor = adversarialActor trainingState,
        designatedSourceUpdate = adversarySourceUpdate trainingState,
        historicalModels = historicalCheckpoints trainingState
    }

    -- Collect experiences
    result <- collectRollout
        config
        (completedUpdates trainingState)
        (onlineActor trainingState)
        opponentPool
        (currentCritic trainingState)
        (rolloutCursor trainingState)

    -- Perform PPO optimization
    (updatedActor, updatedCritic, updatedActorOptim,
        updatedCriticOptim, updatedGenerator) <- PPO.ppoUpdate
            config
            (onlineActor trainingState)
            (currentCritic trainingState)
            (actorOptimizer trainingState)
            (criticOptimizer trainingState)
            (shuffleGenerator trainingState)
            (rolloutBuffer result)

    let optimizedState = 
            trainingState {
                onlineActor = updatedActor,
                currentCritic = updatedCritic,
                actorOptimizer = updatedActorOptim,
                criticOptimizer = updatedCriticOptim,
                shuffleGenerator = updatedGenerator,
                rolloutCursor = finalCursor result}

    let statisticsState = updateStatistics config result optimizedState

    -- Save periodic checkpoint if necessary
    checkpointedState <- handleCheckpoint config statisticsState

    nextState <-
        if completedUpdates checkpointedState < total_ppo_updates config
        then handleTrainingBoundary config checkpointedState
        else pure checkpointedState

    logProgress
        config
        result
        (progressSnapshot statisticsState)
        (progressSnapshot nextState)

    pure nextState

trainLoop ::
    TrainingConfig ->
    TrainingState ->
    IO TrainingState

trainLoop config trainingState =
    if completedUpdates trainingState >= total_ppo_updates config
    then return trainingState
    else do
        nextState <- trainingIteration config trainingState
        trainLoop config nextState

train ::
    TrainingConfig ->
    IO TrainingState
train config = do
    startState <- initializeTraining config
    finalState <- trainLoop config startState
    saveFinalModels config (onlineActor finalState) (currentCritic finalState)
    pure finalState
