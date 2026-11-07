module Main where

import Graphics.Gloss
import Graphics.Gloss.Interface.Pure.Game
import qualified Game
import Physics

main :: IO ()
main =
    play
        (InWindow "Pool Simulator" (1200, 600) (100, 100))
        green
        60
        Game.initialState
        draw
        handleInput
        update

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
            in
                pictures
                    [translate x y $
                        Graphics.Gloss.Interface.Pure.Game.scale 0.2 0.2 $
                            color c $
                                text ("Player " ++ show (player + 1)),
                        translate x (y - 25) $
                        Graphics.Gloss.Interface.Pure.Game.scale 0.15 0.15 $
                            color c $
                                text ("Score: " ++ show score)]

drawWinner :: Game.GameState -> Picture
drawWinner state =
    case Game.winner state of
        Just player ->
            translate (-150) 0 $
                Graphics.Gloss.Interface.Pure.Game.scale 0.3 0.3 $
                    color red $
                        text ("Player " ++ show (player + 1) ++ " wins!")
        Nothing -> Blank

draw :: Game.GameState -> Picture
draw state =
    pictures
        [translate 0 (-300) pocket,
        translate 0 300 pocket,
        translate (-590) (-290) pocket,
        translate 590 (-290) pocket,
        translate 590 290 pocket,
        translate (-590) 290 pocket,
        pictures (zipWith drawBall [0..] (Game.balls state)),
        drawScore state,
        drawWinner state]


pocket :: Picture
pocket = color (withAlpha 0.65 (dark black)) (circleSolid 30)


drawBall :: Int -> Ball -> Picture
drawBall i (Ball (Physics.Vector x y) _ _) =
    translate x y $
        if i >= 8 && i <= 14
        then stripedBall (ballColor i)
        else solidBall (ballColor i)


solidBall :: Color -> Picture
solidBall c = pictures [color c (circleSolid 17.76), color black (circle 17.76)]


stripedBall :: Color -> Picture
stripedBall c = pictures [color white (circleSolid 17.76), color c (rectangleSolid 35.52 10), color black (circle 17.76)]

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

handleInput :: Event -> Game.GameState -> Game.GameState
handleInput event state =
    case event of
        EventKey (SpecialKey KeySpace) Down _ _ -> Game.runSim state
        _ -> state

update :: Float -> Game.GameState -> Game.GameState
update _ state = state