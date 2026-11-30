module Training.Checkpoint where

import Models.Actor
import Models.Critic
import Training.Config

import Torch.Serialize (saveParams, loadParams)

import System.Directory (createDirectoryIfMissing)
import System.FilePath ((</>))


data ModelCheckpoint = ModelCheckpoint {
    checkpointUpdate :: Int,
    checkpointActorPath :: FilePath
}
    deriving (Show, Eq)


shouldCheckpoint :: TrainingConfig -> Int -> Bool
shouldCheckpoint config updates =
    interval > 0 &&
    updates > 0 &&
    updates `mod` interval == 0
    where
        interval = model_checkpoint_interval config


-- Save the current online actor and critic.

saveCheckpoint ::
    TrainingConfig ->
    Int ->
    Actor ->
    IO ModelCheckpoint

saveCheckpoint config updates actor = do
    let
        dir = checkpoint_directory config
        actorPath = dir </> ("actor-" ++ show updates ++ ".pt")

    createDirectoryIfMissing True dir

    saveParams actor actorPath

    pure ModelCheckpoint {
        checkpointUpdate = updates,
        checkpointActorPath = actorPath
    }


-- Load a historical actor.

loadHistoricalActor ::
    Actor ->
    ModelCheckpoint ->
    IO Actor

loadHistoricalActor template checkpoint =
    loadParams template (checkpointActorPath checkpoint)


-- Save final trained models regardless of checkpoint interval.

saveFinalModels ::
    TrainingConfig ->
    Actor ->
    Critic ->
    IO ()

saveFinalModels config actor critic = do
    let dir = checkpoint_directory config </> "final"

    createDirectoryIfMissing True dir

    saveParams actor (dir </> "actor.pt")
    saveParams critic (dir </> "critic.pt")