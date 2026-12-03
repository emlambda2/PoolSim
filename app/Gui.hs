module Main where

import Graphics.Gloss
import Graphics.Gloss.Interface.IO.Game
import qualified Game
import Models.Actor
import Training.Checkpoint
import Torch (sample)
import Physics

data UIState = UIState
    {gameState :: Game.GameState,
    mousePosition :: (Float, Float),
    aimStart :: (Float, Float),
    aiming :: Bool,
    shotOrigin :: Maybe Game.GameState
    }

loadActor :: FilePath -> IO Actor
loadActor actorPath = do
    actorTemplate <- sample defaultActorSpec

    let checkpoint = ModelCheckpoint
            {checkpointUpdate = 0, checkpointActorPath = actorPath}

    actor <- loadHistoricalActor actorTemplate checkpoint

    pure (actor)

main :: IO ()
main = do
    actor <- loadActor "path_to_models/final/actor.pt"

    playIO
        (InWindow "Pool Simulator" (1200, 600) (100, 100))
        green
        60
        (UIState Game.initialState (0, 0) (0, 0) False Nothing)
        (pure . drawUI)
        (handleInput actor)
        (update actor)


actorTurn :: Actor -> UIState -> IO UIState
actorTurn actor ui = do
    let state = gameState ui

    sampled <- sampleAction actor state

    putStrLn $ "Actor sampled action: " ++ show sampled
    putStrLn $ "Actor executed action: " ++ show (executedAction sampled)

    beginAction actor state (executedAction sampled) ui

humanAction ::
    Game.GameState ->
    (Float, Float) ->
    (Float, Float) ->
    Game.Action

humanAction state (startX, startY) (endX, endY)
    | Game.ballInHand state =
        Game.PlaceCueBall (endX, endY)

    | otherwise =
        let
            dx = startX - endX
            dy = startY - endY
            magnitude = sqrt (dx * dx + dy * dy)

            maxPower = 800
            power = min maxPower (magnitude * 3)

            scale
                | magnitude == 0 = 0
                | otherwise = power / magnitude

        in
            Game.Shoot (dx * scale, dy * scale)

beginAction :: Actor -> Game.GameState -> Game.Action -> UIState -> IO UIState
beginAction actor state (Game.PlaceCueBall pos) ui = do
    let newState = Game.takeTurn state (Game.PlaceCueBall pos)
        newUI = ui { gameState = newState }

    if not (Game.gameOver newState)
        && not (Game.ballInHand newState)
        && Game.currentPlayer newState == 1
    then actorTurn actor newUI
    else pure newUI

beginAction actor state (Game.Shoot velocity) ui = do
    putStrLn $ "Shooting with velocity: " ++ show velocity
    case Game.startShot state velocity of
        Nothing -> pure ui
        Just shotBalls ->
            pure ui
                {gameState = state {Game.balls = shotBalls}, shotOrigin = Just state}


handleInput :: Actor -> Event -> UIState -> IO UIState
handleInput actor event ui =
    case event of
        EventMotion position ->
            pure ui {mousePosition = position}

        EventKey (MouseButton LeftButton) Down _ position ->
            pure ui
                {aimStart = position, mousePosition = position, aiming = True}

        EventKey (MouseButton LeftButton) Up _ position ->
            if aiming ui
            then do
                let action = humanAction
                        (gameState ui)
                        (aimStart ui)
                        position

                newUI <- beginAction actor (gameState ui) action ui

                pure newUI
                    {mousePosition = position, aiming = False}
            else pure ui

        _ -> pure ui


update :: Actor -> Float -> UIState -> IO UIState
update actor _ ui =
    case shotOrigin ui of
        Nothing -> pure ui

        Just origin ->
            let
                movingBalls = Game.advanceShot
                    Game.FastPhysics
                    3.354312e-2
                    50
                    (Game.balls (gameState ui))

                movingState = (gameState ui)
                    {Game.balls = movingBalls}
            in
                if Game.shotFinished movingBalls
                then do
                    let finalState = Game.finishShot origin movingBalls
                        finishedUI = ui
                            { gameState = finalState, shotOrigin = Nothing}

                    if not (Game.gameOver finalState)
                        && Game.currentPlayer finalState == 1
                    then actorTurn actor finishedUI
                    else pure finishedUI

                else pure ui {gameState = movingState}


drawUI :: UIState -> Picture
drawUI ui =
    pictures
        [draw (gameState ui),
        if aiming ui
            then drawAim (aimStart ui) (mousePosition ui)
            else Blank
        ]


drawAim :: (Float, Float) -> (Float, Float) -> Picture
drawAim (sx, sy) (mx, my) =
    color white $
        line [(sx, sy), (mx, my)]


drawScore :: Game.GameState -> Picture
drawScore state =
    pictures [drawPlayer 0, drawPlayer 1]
    where
        drawPlayer player =
            let
                x = -570
                y = 250 - fromIntegral player * 70
                score = Game.scores state !! player
                c = if Game.currentPlayer state == player
                    then red
                    else white
                label = case Game.playerGroups state of
                    Just groups ->
                        case groups !! player of
                            Game.Solids -> "Solids"
                            Game.Stripes -> "Stripes"
                    Nothing -> "Player " ++ show (player + 1)
            in
                pictures
                    [translate x y $
                        Graphics.Gloss.scale 0.2 0.2 $
                            color c $
                                text label,
                    translate x (y - 25) $
                        Graphics.Gloss.scale 0.15 0.15 $
                            color c $
                                text ("Score: " ++ show score)]


drawWinner :: Game.GameState -> Picture
drawWinner state =
    case Game.winner state of
        Just player ->
            translate (-150) 0 $
                Graphics.Gloss.scale 0.3 0.3 $
                    color red $
                        text ("Player " ++ show (player + 1) ++ " wins!")
        Nothing -> Blank


draw :: Game.GameState -> Picture
draw state =
    pictures
        [translate 0 (-300) pocket, translate 0 300 pocket, translate (-590) (-290) pocket, translate 590 (-290) pocket,
        translate 590 290 pocket, translate (-590) 290 pocket, pictures (zipWith drawBall [0..] (Game.balls state)),
        drawScore state, drawWinner state]


pocket :: Picture
pocket = color (withAlpha 0.65 (dark black)) (circleSolid 30)


drawBall :: Int -> Ball -> Picture
drawBall i (Ball (Physics.Vector x y) _ _) =
    translate x y $
        if i >= 8 && i <= 14
        then stripedBall (ballColor i)
        else solidBall (ballColor i)


solidBall :: Color -> Picture
solidBall c =
    pictures
        [color c (circleSolid 17.76), color black (circle 17.76)]


stripedBall :: Color -> Picture
stripedBall c =
    pictures
        [color white (circleSolid 17.76), color c (rectangleSolid 35.52 10), color black (circle 17.76)]


ballColor :: Int -> Color
ballColor 0  = makeColorI 255 255 0 255
ballColor 1  = makeColorI 0 0 255 255
ballColor 2  = makeColorI 255 0 0 255
ballColor 3  = makeColorI 128 0 128 255
ballColor 4  = makeColorI 255 165 0 255
ballColor 5  = makeColorI 0 128 0 255
ballColor 6  = makeColorI 128 0 0 255
ballColor 7  = black
ballColor 8  = makeColorI 255 255 0 255
ballColor 9  = makeColorI 0 0 255 255
ballColor 10 = makeColorI 255 0 0 255
ballColor 11 = makeColorI 128 0 128 255
ballColor 12 = makeColorI 255 165 0 255
ballColor 13 = makeColorI 0 128 0 255
ballColor 14 = makeColorI 128 0 0 255
ballColor 15 = white
ballColor _  = white
