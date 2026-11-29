module Training.Advantage where

import Game
import Training.Data
import Training.Config


gAE :: TrainingConfig -> Trajectory -> ([Double], [Double])
gAE config t =
    let
        nextStep (Transition _ _ _ r terminal _ _ _ _ v v') (a', advs, returns) =  -- assume that V_tar(s) and V_tar(s') have already been computed
            let
                m = if terminal then 0 else 1
                delta = r + gamma config * v' * m - v
                adv = delta + gamma config * lambda config * a' * m
            in
                (adv, adv:advs, (adv+v):returns)

        (_, advantages, returns) = foldr nextStep (0, [], []) t
    in
        (advantages, returns)