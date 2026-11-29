module Training.Adversary where

import Training.Config
import Training.Checkpoint
import Models.Actor

import System.Random (randomRIO)

data OpponentSource =
      CurrentAdversary Int 
    | HistoricalAdversary Int --PPO update from which adversary is from 
    deriving (Show, Eq)

data EpisodeOpponent = EpisodeOpponent {
    opponentActor :: Actor,
    opponentSource :: OpponentSource
}

data OpponentPool = OpponentPool {
    designatedActor :: Actor,
    designatedSourceUpdate :: Int, 
    historicalModels :: [ModelCheckpoint]
}

selectOpponent ::
    TrainingConfig ->
    OpponentPool ->
    IO EpisodeOpponent

selectOpponent config pool
    | null eligibleModels =
        pure currentOpponent

    | otherwise = do
        p <- randomRIO (0.0, 1.0 :: Float)

        if p < prob_historical_model config
        then do
            idx <- randomRIO (0, length eligibleModels - 1)
            let checkpoint = eligibleModels !! idx

            actor <- loadHistoricalActor
                (designatedActor pool)
                checkpoint
            
            pure EpisodeOpponent {
                opponentActor = actor,
                opponentSource = HistoricalAdversary (checkpointUpdate checkpoint)
            }
        else pure currentOpponent

    where
        currentOpponent = EpisodeOpponent {
            opponentActor = 
                designatedActor pool,
            opponentSource =
                CurrentAdversary (designatedSourceUpdate pool)
        }

        eligibleModels =
            filter
                (\cp -> checkpointUpdate cp
                    < designatedSourceUpdate pool)
                (historicalModels pool)