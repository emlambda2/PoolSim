module Physics where
import Graphics.Gloss
import Graphics.Gloss.Interface.IO.Animate

data Vector = Vector Float Float
    deriving (Show)

type Position = Physics.Vector
type Velocity = Physics.Vector
type Time = Float
type AngularVelocity = Float

data Ball = Ball Position Velocity AngularVelocity
    deriving (Show)

type Balls = [Ball]

{-
ball diameter: 2.25 in
ball mass: 6 oz
ball mass moment of inertia: 2/5 mR2
ball-ball coefficient of friction (μ): 0.03-0.08
ball-ball coefficient of restitution (e): 0.92-0.98
ball-cloth coefficient of rolling resistance (μ): 0.005 – 0.015
ball-cloth coefficient of sliding friction (μ): 0.15-0.4 (typical value: 0.2)
ball-cloth spin deceleration rate: 5-15 rad/sec2
ball-rail coefficient of restitution (e): 0.6-0.9
ball-table coefficient of restitution (e): 0.5-0.7
cue-tip-ball coefficient of friction (μ): 0.6
cue-tip-ball coefficient of restitution (e): 0.71-0.75 (leather tip), 0.81-0.87 (phenolic tip)

from https://drdavepoolinfo.com/faq/physics/physical-properties/
-}
-- inches * 15.7894736842 = pixels for position/display
muRolling :: Float
muRolling = 0.08
muSliding :: Float
muSliding = 0.2
-- we're assuming a single point of contact between the ball and the cloth, so spin in the z direction would continue forever without this friction param... maybe this is okay?
muZAxis :: Float
muZAxis = 0.2

mI :: Float
mI = 0.4

g :: Float
-- 386.2205in/s^2
g = 386.2205

--ball-rail restitution
e :: Float
e = 0.8

--ball-ball restitution
b :: Float
b = 0.99

radius :: Float
radius = 1.125

{-Vector helper functions-}

magnitude :: Physics.Vector -> Float
magnitude (Physics.Vector x y) = sqrt (x^2 + y^2)

scale :: Float -> Physics.Vector -> Physics.Vector
scale a (Physics.Vector x y) = Physics.Vector (a*x) (a*y)

normalize :: Physics.Vector -> Physics.Vector
normalize v
    | magnitude v == 0 = Physics.Vector 0 0
    | otherwise = Physics.scale (1 / magnitude v) v

add :: Physics.Vector -> Physics.Vector -> Physics.Vector
add (Physics.Vector x1 y1) (Physics.Vector x2 y2) =
    Physics.Vector (x1+x2) (y1+y2)

subtract :: Physics.Vector -> Physics.Vector -> Physics.Vector
subtract (Physics.Vector x1 y1) (Physics.Vector x2 y2) =
    Physics.Vector (x1-x2) (y1-y2)

dot :: Physics.Vector -> Physics.Vector -> Float
dot (Physics.Vector x1 y1) (Physics.Vector x2 y2) = x1*x2 + y1*y2

project :: Physics.Vector -> Physics.Vector -> Physics.Vector
project v n = Physics.scale (dot v n) n

{-Constraints-}

-- 0 \leq t \leq |v|/mu*g
truncateTime :: Velocity -> Time -> Time
truncateTime v t = min (magnitude v / (muSliding*g)) t

-- x axis [-600,600]
inBoundsX :: Position -> (Bool, Float)
inBoundsX (Physics.Vector x _)
    | (x) < (-582.24) = (False, -582.24)
    | (x) > (582.24) = (False, 582.24)
    | otherwise = (True, x)

inPocket :: Position -> Bool
inPocket (Physics.Vector x y)
    | abs x <= 30 && abs y >= 282.24 = True
    | x <= -572.24 && abs y >= 272.24 = True
    | x >= 572.24 && abs y >= 272.24 = True
    | otherwise = False

-- y axis [-300,300]
inBoundsY :: Position -> (Bool, Float)
inBoundsY (Physics.Vector _ y)
    | (y) < (-282.24) = (False, -282.24)
    | (y) > (282.24) = (False, 282.24)
    | otherwise = (True, y)

ballsTouch :: Ball -> Ball -> Bool
ballsTouch (Ball (Vector x1 y1) _ _) (Ball (Vector x2 y2) _ _) = (x1-x2)^2 + (y1-y2)^2 < 35.526^2

{-Rolling equations of motion in 2D-}

velocityAt :: Ball -> Time -> Velocity
velocityAt (Ball _ v0 0) t =
    let t' = truncateTime v0 t
        speed = magnitude v0 - muSliding * g * t'
    in Physics.scale speed (normalize v0)

positionAt :: Ball -> Time -> Position
positionAt (Ball p v 0) t =
    let t' = truncateTime v t
    in add p (add (Physics.scale t' v) (Physics.scale (-(1/2) * muSliding * g * t'^2) (normalize v)))

-- let's just represent this as a cylinder for now
-- TODO
angularAcceleration :: Float
angularAcceleration =
    (5/2) * muSliding * g / radius

{-Driver functions-}

moveBall :: Ball -> Time -> Ball
moveBall (Ball p v 0) dt =
    Ball newPosition v 0
    where
        newPosition = positionAt (Ball p v 0) dt

railCollision :: Ball -> Ball
railCollision (Ball (Physics.Vector x y) (Physics.Vector vx vy) 0)
    | pocketed = (Ball (Physics.Vector (-10000.0) (-10000.0)) (Physics.Vector 0.0 0.0) 0)
    | not (bx)=
        Ball
            (Physics.Vector nx y)
            (Physics.Vector (-e * vx) vy)
            0

    | not (by)=
        Ball
            (Physics.Vector x ny)
            (Physics.Vector vx (-e * vy))
            0

    | otherwise =
        Ball (Physics.Vector x y) (Physics.Vector vx vy) 0
    where
        pocketed = inPocket (Physics.Vector x y); (bx, nx) = inBoundsX (Physics.Vector x y); (by, ny) = inBoundsY (Physics.Vector x y)

ballCollision :: Ball -> Ball -> (Ball, Ball)
ballCollision (Ball pA vA 0) (Ball pB vB 0)
    | ballsTouch (Ball pA vA 0) (Ball pB vB 0) = 
        let diameter = 35.526

            difference = Physics.subtract pA pB
            distance = Physics.magnitude difference

            normal
                | distance > 0.000001 = Physics.scale (1 / distance) difference
                | otherwise = Physics.Vector 1 0

            overlap = max 0 (diameter - distance)
            correction = Physics.scale (overlap / 2 + 0.001) normal

            newPA = Physics.add pA correction
            newPB = Physics.subtract pB correction

            vA' = Physics.subtract vA vB

            vB' = project vA' normal
            vA'' = Physics.subtract vA' vB'

            newVA = add vA'' vB
            newVB = add vB' vB

        in (Ball newPA newVA 0, Ball newPB newVB 0)
    | otherwise = (Ball pA vA 0, Ball pB vB 0)

checkBall :: Balls -> Ball -> Balls
checkBall processed current =
    let (newCurrent, newProcessed) =
            foldl checkAgainst (current, []) processed
    in newProcessed ++ [newCurrent]

checkAgainst :: (Ball, Balls) -> Ball -> (Ball, Balls)
checkAgainst (current, updated) other
    | ballsTouch current other =
        let (newCurrent, newOther) = ballCollision current other
        in (newCurrent, updated ++ [newOther])
    | otherwise =
        (current, updated ++ [other])

ballCollisions :: Balls -> Balls
ballCollisions balls = foldl checkBall [] balls

step :: Ball -> Time -> Ball
step (Ball p v 0) dt
    | magnitude v < 0.0001 = Ball p (Physics.Vector 0 0) 0
    | otherwise =
        let newVelocity = velocityAt (Ball p v 0) dt
            newPosition = positionAt (Ball p v 0) dt
            movedBall = Ball newPosition newVelocity 0
        in railCollision movedBall

stepBalls :: Balls -> Time -> Balls
stepBalls balls dt =
    let movedBalls = map (`step` dt) balls
    in ballCollisions movedBalls

simulate :: Balls -> Time -> [Balls]
simulate initialBalls dt =
    iterate (`stepBalls` dt) initialBalls

