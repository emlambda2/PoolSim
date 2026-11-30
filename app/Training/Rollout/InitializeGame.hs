module Training.Rollout.InitializeGame where

import Game
import Training.Config
import Training.Data
import Training.Rollout.Data
import System.Random (randomRIO)

assignPlayers ::
    TrainingConfig ->
    Int ->
    IO PlayerAssignment
assignPlayers config episode
    | Alternating <- player_assignment_strategy config =
        pure (PlayerAssignment (episode `mod` 2))
    | RandomAssignment <- player_assignment_strategy config =
        PlayerAssignment <$> randomRIO (0,1)
    | FixedPlayer turn <- player_assignment_strategy config =
        pure (PlayerAssignment turn)

-- Initialize Game
startEpisode ::
    TrainingConfig ->
    Int ->
    IO RolloutCursor
startEpisode config episode = do
    assignment <- assignPlayers config episode

    return RolloutCursor{
        currentState = initialState,
        currentAssignment = assignment,
        episodeNumber = episode,
        currentOpponent = Nothing
    }