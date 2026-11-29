module Training.Rollout.PerspectiveValues where

import Game
import Models.Critic
import Training.Data
import Training.Rewards

import qualified Environment.Interface as Env

targetPerspective ::
    PlayerAssignment ->
    GameState ->
    Float ->
    Float
    
targetPerspective assignment state x
    | currentPlayer state == online_player assignment = x
    | otherwise = negate x

-- Reward from online perspective
rolloutReward ::
    PlayerAssignment ->
    GameState ->
    GameState ->
    Float

rolloutReward assignment state nextState =
    targetPerspective assignment state (getReward state nextState)

-- Critic estimate from online player's persepctive
rolloutValue ::
    Critic ->
    PlayerAssignment ->
    GameState ->
    Float

rolloutValue critic assignment state
    | Env.isTerminal state = 0
    | otherwise =
        targetPerspective assignment state (predictValue critic state)