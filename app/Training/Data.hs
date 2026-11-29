module Training.Data where
import Game

type PlayerTurn = Int
type Result = Int

data PolicySource
    = Online
    | Adversary
    deriving (Eq,Show)

newtype PlayerAssignment =
    PlayerAssignment {online_player :: PlayerTurn}
    deriving (Eq, Show)

data Transition = Transition
    { 
    state :: GameState, 
    action :: Action,
    raw_action :: (Float, Float),
    next_state :: GameState,
    reward :: Float,
    terminal :: Bool,
    acting_player :: PlayerTurn,
    policy_source :: PolicySource,
    player_assignment :: PlayerAssignment,
    oldLogProb :: Float,
    valueEstimate :: Float,
    nextValueEstimate :: Float
    }

type Trajectory = [Transition]

type RolloutBuffer = [Trajectory]

data TrainingSample = TrainingSample {
    transition :: Transition,
    advantage :: Float,
    valueTarget :: Float
}

--- Helper methods ---

adversaryPlayer :: PlayerAssignment -> PlayerTurn
adversaryPlayer assignment = 1 - online_player assignment

getPolicySource :: PlayerAssignment -> GameState -> PolicySource
getPolicySource assignment st
    | currentPlayer st == online_player assignment = Online
    | otherwise = Adversary