module Game
    (GameState(..),
    BallGroup(..),
    Action(..),
    initialState,
    isPocketed,
    runSim
    ) where

import Data.IORef
import Physics
import System.Random (mkStdGen, randomR, StdGen)


physicsTimeStep :: Float
physicsTimeStep = 0.00005

data GameState = GameState
    {balls :: Balls,
    ballInHand :: Bool,
    currentPlayer :: Int,
    playerGroups :: Maybe [BallGroup],
    scores :: [Int],
    gameOver :: Bool,
    winner :: Maybe Int
    }
    deriving Show

data BallGroup = Solids | Stripes
    deriving (Eq, Show)

data Action = 
    Shoot (Float, Float) | 
    PlaceCueBall (Float, Float) 
    deriving (Show, Eq)

d :: Float
d = 35.9263157895
h :: Float
h = d * sqrt 3 / 2

rack :: Balls
rack =
    [Ball (Physics.Vector 300 0) (Physics.Vector 0 0) 0,

    Ball (Physics.Vector (300+h) (-d/2)) (Physics.Vector 0 0) 0,
    Ball (Physics.Vector (300+2*h) d) (Physics.Vector 0 0) 0,
    
    Ball (Physics.Vector (300+3*h) (-3*d/2)) (Physics.Vector 0 0) 0,
    Ball (Physics.Vector (300+4*h) (2*d)) (Physics.Vector 0 0) 0,
    Ball (Physics.Vector (300+4*h) (-d)) (Physics.Vector 0 0) 0,
    
    Ball (Physics.Vector (300+3*h) (d/2)) (Physics.Vector 0 0) 0,
    Ball (Physics.Vector (300+2*h) 0) (Physics.Vector 0 0) 0,
    Ball (Physics.Vector (300+h) (d/2)) (Physics.Vector 0 0) 0,
    Ball (Physics.Vector (300+2*h) (-d)) (Physics.Vector 0 0) 0,
    
    Ball (Physics.Vector (300+3*h) (3*d/2)) (Physics.Vector 0 0) 0,
    Ball (Physics.Vector (300+4*h) (-2*d)) (Physics.Vector 0 0) 0,
    Ball (Physics.Vector (300+4*h) d) (Physics.Vector 0 0) 0,
    Ball (Physics.Vector (300+3*h) (-d/2)) (Physics.Vector 0 0) 0,
    Ball (Physics.Vector (300+4*h) 0) (Physics.Vector 0 0) 0,
    
    Ball (Physics.Vector (-300) 0) (Physics.Vector 20 0) 0]

initialState :: GameState
initialState = GameState
    {balls = rack,
    ballInHand = False,
    currentPlayer = 0,
    playerGroups = Nothing,
    scores = [0,0],
    gameOver = False,
    winner = Nothing
    }

legalPlace :: Balls -> (Float, Float) -> (Float, Float)
legalPlace [] (x, y) = (x, y)
legalPlace ((Ball (Physics.Vector mx my) _ _):bs) (x, y) 
    | sqrt ((x - mx)^2 + (y - my)^2) < 35.52 = let
            dx = x - mx
            dy = y - my
            scale = 35.52 / sqrt ((x - mx)^2 + (y - my)^2)
            newPos = (mx + dx * scale, my + dy * scale)
        in legalPlace bs newPos
    | otherwise = legalPlace bs (x, y)

placeCueBall :: Balls -> Balls -> (Float, Float) -> Balls
placeCueBall bs [] _ = []
placeCueBall bs [_] (mx, my) = let
    (dx, dy) = legalPlace bs (mx,my)
    in [Ball (Physics.Vector dx dy) (Physics.Vector 0 0) 0]
placeCueBall bi (b:bs) pos = b : placeCueBall bi bs pos

pocketed :: Balls -> Balls -> Int -> [Int]
pocketed [b] [b'] s = []
pocketed ((Ball (Physics.Vector x y) _ _):bs) ((Ball (Physics.Vector x' y') _ _):bs') s
    | (x <= (-5000)) && (x' <= (-5000)) = pocketed bs bs' (s+1)
    | x' <= (-5000) = s: (pocketed bs bs' (s+1))
    | otherwise = pocketed bs bs' (s+1)

playerBallsDown :: [Int] -> BallGroup -> [Int]
playerBallsDown xs group = [x | x <- xs, (group == Solids && x < 8) || (group == Stripes && x > 8)]

updateScore :: [Int] -> Int -> Int -> [Int]
updateScore scores player amount =
    take player scores
        ++ [scores !! player + amount]
        ++ drop (player + 1) scores

takeTurn :: GameState -> Action -> GameState
takeTurn state (PlaceCueBall pos)
    | ballInHand state = state {balls = placeCueBall (balls state) (balls state) pos, ballInHand = False}
    | otherwise = state
takeTurn state (Shoot velocity)
    | ballInHand state = state
    | gameOver state = state
    | otherwise =
        let
            shotBalls = shootCueBall (balls state) velocity
            finalBalls = simulateUntilStopped shotBalls
            wasScratch = scratch finalBalls
            ballsDown = pocketed (balls state) finalBalls 0
            playGroups = case playerGroups state of
                Nothing ->
                    if length ballsDown >= 1
                        then
                            if currentPlayer state == 0
                                then if ballsDown !! 0 < 8
                                    then Just [Solids, Stripes]
                                    else Just [Stripes, Solids]
                                else if ballsDown !! 0 < 8
                                    then Just [Stripes, Solids]
                                    else Just [Solids, Stripes]
                        else Nothing
                Just xs -> Just xs

            yourBallsDown = case playGroups of
                Nothing -> []
                Just groups -> playerBallsDown ballsDown (groups !! (currentPlayer state))

            currentPlay = case playGroups of
                Nothing -> 1 - currentPlayer state
                Just groups -> if (length yourBallsDown) > 0
                    then currentPlayer state
                    else 1 - currentPlayer state
            score = ((fromEnum wasScratch)*(-5)) + ((length yourBallsDown)*5) + (((length ballsDown)-(length yourBallsDown))*(-1)) - 1
            newState = state
                {balls = finalBalls,
                ballInHand = wasScratch,
                playerGroups = playGroups,
                scores = updateScore (scores state) (currentPlayer state) score,
                currentPlayer = currentPlay
                }
        in gameDone newState

shootCueBall :: Balls -> (Float, Float) -> Balls
shootCueBall balls (mx, my) =
    case reverse balls of
        (Ball (Physics.Vector cx cy) _ _ : rest) ->
            let
                direction = Physics.Vector (cx - mx) (cy - my)
                speed = Physics.magnitude direction * 5
                velocity = Physics.scale speed (Physics.normalize direction)
                newCueBall =
                    Ball
                        (Physics.Vector cx cy)
                        velocity
                        0
            in reverse (newCueBall : rest)
        _ -> balls

scratch :: Balls -> Bool
scratch balls =
    case reverse balls of
        (Ball (Physics.Vector x y) _ _ : _) -> x <= -5000 && y <= -5000
        _ -> False

tableStable :: Balls -> Bool
tableStable balls =
    all stopped balls
    where
        stopped (Ball (Physics.Vector x y) v _)
            | x <= -5000 && y <= -5000 = True
            | otherwise = Physics.magnitude v < 0.0001

simulateUntilStopped :: Balls -> Balls
simulateUntilStopped = go 0
    where
        maxSteps = 500000
        go n balls
            | tableStable balls = balls
            | n >= maxSteps = balls
            | otherwise = go (n + 1) (Physics.stepBalls balls physicsTimeStep)

gameDone :: GameState -> GameState
gameDone state
    | not (eightBallPocketed (balls state)) = state
    | playerCleared = state
            {gameOver = True,
            winner = Just (currentPlayer state),
            scores = updateScore
            (updateScore (scores state) (currentPlayer state) 100)
            opponentPlayer (-100)}
    | otherwise = state
            {gameOver = True,
            winner = Just opponentPlayer,
            scores = updateScore
            (updateScore (scores state) (currentPlayer state) (-1000))
            opponentPlayer 100}
    where
        opponentPlayer = (1 - (currentPlayer state))
        currentGroupCleared =
            case playerGroups state of
                Nothing -> False
                Just xs -> case xs !! (currentPlayer state) of
                    Solids  -> solidsCleared (balls state)
                    Stripes -> stripesCleared (balls state)
        playerCleared = currentGroupCleared

isPocketed :: Ball -> Bool
isPocketed (Ball (Physics.Vector x y) _ _) = (x <= -5000) && (y <= -5000)

solidsCleared :: Balls -> Bool
solidsCleared balls = all isPocketed (take 7 balls)

stripesCleared :: Balls -> Bool
stripesCleared balls = all isPocketed (take 7 (drop 8 balls))

eightBallPocketed :: Balls -> Bool
eightBallPocketed balls = isPocketed (balls !! 7)

runSim :: GameState -> GameState
runSim = go 0 (mkStdGen 0)
    where
        maxSteps = 1
        go n gen state
            | gameOver state = state
            | n >= maxSteps = state
            | otherwise =
                case ballInHand state of
                    True ->
                        let
                            (px, gen') = randomR (-450, 450) gen
                            (py, gen'') = randomR (-200, 200) gen'
                            newState = takeTurn state (PlaceCueBall (px, py))
                        in go (n + 1) gen'' newState
                    False ->
                        let
                            (vx, gen') = randomR (-100, 100) gen
                            (vy, gen'') = randomR (-100, 100) gen'
                            newState = takeTurn state (Shoot (vx, vy))
                        in go (n + 1) gen'' newState