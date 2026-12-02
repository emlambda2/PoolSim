module Tests.Evaluation where

import qualified Game as G
import qualified Models.Actor as A
import qualified Torch as T

import Training.Checkpoint

data MatchResult
    = ActorAWins
    | ActorBWins
    | Draw
    | ActionLimitReached
    deriving (Eq, Show)

evaluationMaxTimeStep :: Float
evaluationMaxTimeStep = 0.05

loadActor :: FilePath -> IO A.Actor
loadActor path = do
    template <- T.sample A.defaultActorSpec :: IO A.Actor
    loadHistoricalActor template (ModelCheckpoint 0 path)

getMatchResult :: G.GameState -> Int -> MatchResult
getMatchResult state playerA =
    case G.winner state of
        Nothing -> Draw
        Just player ->
            if player == playerA
            then ActorAWins
            else ActorBWins

reachedLimit :: Maybe Int -> Int -> Bool
reachedLimit Nothing _ = False
reachedLimit (Just limit) n = n >= limit

playGame :: G.PhysicsMode
         -> Maybe Int
         -> A.Actor
         -> A.Actor
         -> Int
         -> IO (MatchResult, Int)

playGame mode maxActions actorA actorB playerA =
    go G.initialState 0
    where
        go :: G.GameState -> Int -> IO (MatchResult, Int)
        go state n
            | G.gameOver state =
                pure (getMatchResult state playerA, n)

            | reachedLimit maxActions n =
                pure (ActionLimitReached, n)

            | otherwise = do
                let actor =
                        if G.currentPlayer state == playerA
                        then actorA
                        else actorB

                sampled <- A.sampleAction actor state

                let action = A.executedAction sampled

                    nextState =
                        G.takeTurnWith
                            mode
                            evaluationMaxTimeStep
                            state
                            action

                go nextState (n + 1)

playGames :: G.PhysicsMode
          -> Maybe Int
          -> A.Actor
          -> A.Actor
          -> Int
          -> IO [(MatchResult, Int)]

playGames mode maxActions actorA actorB numGames =
    go 0
    where
        go :: Int -> IO [(MatchResult, Int)]
        go n
            | n >= numGames = pure []
            | otherwise = do
                let playerA = n `mod` 2

                (result, actions) <-
                    playGame mode maxActions actorA actorB playerA

                putStrLn $
                    "Game " ++ show (n + 1)
                    ++ "/" ++ show numGames
                    ++ " | Actor A: Player " ++ show (playerA + 1)
                    ++ " | Result: " ++ show result
                    ++ " | Actions: " ++ show actions

                remainingResults <- go (n + 1)

                pure ((result, actions) : remainingResults)

percentage :: Int -> Int -> Float
percentage _ 0 = 0
percentage x n =
    100 * fromIntegral x / fromIntegral n


printResults :: [(MatchResult, Int)] -> IO ()
printResults results = do
    let outcomes = map fst results

        total = length outcomes

        winsA = length (filter (== ActorAWins) outcomes)
        winsB = length (filter (== ActorBWins) outcomes)
        draws = length (filter (== Draw) outcomes)
        timeouts = length (filter (== ActionLimitReached) outcomes)

        completed = winsA + winsB + draws

        totalActions = sum (map snd results)

    putStrLn "\nEvaluation Results"

    putStrLn $ "Total games: " ++ show total
    putStrLn $ "Completed games: " ++ show completed
    putStrLn $ "Actor A wins: " ++ show winsA
    putStrLn $ "Actor B wins: " ++ show winsB
    putStrLn $ "Draws: " ++ show draws
    putStrLn $ "Action limit reached: " ++ show timeouts

    if completed == 0
        then putStrLn "No completed games"
        else do
            putStrLn $ "Actor A winrate: "
                ++ show (percentage winsA completed) ++ "%"

            putStrLn $ "Actor B winrate: "
                ++ show (percentage winsB completed) ++ "%"

            putStrLn $ "Draw rate: "
                ++ show (percentage draws completed) ++ "%"

    if total == 0
        then pure ()
        else putStrLn $ "Average actions per game: "
            ++ show (fromIntegral totalActions
                     / fromIntegral total :: Float)

evaluateActors :: G.PhysicsMode
               -> Int
               -> Maybe Int
               -> FilePath
               -> FilePath
               -> IO ()

evaluateActors mode numGames maxActions pathA pathB
    | numGames <= 0 =
        putStrLn "Number of games must be positive"

    | otherwise = do
        actorA <- loadActor pathA
        actorB <- loadActor pathB

        putStrLn $ "Actor A: " ++ pathA
        putStrLn $ "Actor B: " ++ pathB
        putStrLn $ "Physics: " ++ show mode
        putStrLn $ "Games: " ++ show numGames
        putStrLn $ "Action limit: " ++ show maxActions
        putStrLn ""

        results <-
            playGames mode maxActions actorA actorB numGames

        printResults results