module Training.Data where
import Game

type PlayerTurn = Int
type Result = Int

data PolicySource
    = Online
    | Adversary
    deriving (Eq,Show)

data Transition = Transition
    { 
    state :: GameState, 
    action :: Action,
    next_state :: GameState,
    reward :: Float,
    terminal :: Bool,
    acting_player :: PlayerTurn,
    policy_source :: PolicySource,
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