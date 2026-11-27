Module Data where
import Game

type PlayerTurn = Int
type Result = Int

data PolicySource
    = Online
    | Adversary
    deriving (Eq,Show)

data Transition
    { state :: GameState
    , action :: Action
    , next_state :: GameState
    , reward :: Int
    , terminal :: Bool
    , acting_player :: PlayerTurn
    , policy_source :: PolicySource
    , oldLogProb :: Float
    , valueEstimate :: Float}

type Trajectory = [Transition]