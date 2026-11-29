module Training.Rollout (
    RolloutCursor(..),
    RolloutResult(..),
    startEpisode,
    collectRollout
) where

import Training.Rollout.Data
import Training.Rollout.InitializeGame (startEpisode)
import Training.Rollout.RolloutCollection (collectRollout)