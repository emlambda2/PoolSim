module Training.Rollout.Data where

import Game
import Training.Data
import Training.Adversary (EpisodeOpponent)

data RolloutCursor = RolloutCursor {
    currentState :: GameState,
    currentAssignment :: PlayerAssignment,
    episodeNumber :: Int,
    currentOpponent :: Maybe EpisodeOpponent
}

-- Result of collecting an entire rollout buffer.
data RolloutResult = RolloutResult {
    rolloutBuffer :: RolloutBuffer,
    finalCursor :: RolloutCursor,
    completedGames :: [Result],
    currentAdversaryGames :: [Result],
    historicalAdversaryGames :: [Result]
}
