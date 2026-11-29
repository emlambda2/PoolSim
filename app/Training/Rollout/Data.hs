module Training.Rollout.Data where

import Game
import Training.Data

data RolloutCursor = RolloutCursor {
    currentState      :: GameState,
    currentAssignment :: PlayerAssignment,
    episodeNumber     :: Int
}

-- Result of collecting an entire rollout buffer.
data RolloutResult = RolloutResult {
    rolloutBuffer  :: RolloutBuffer,
    finalCursor    :: RolloutCursor,
    completedGames :: [Result]
}
