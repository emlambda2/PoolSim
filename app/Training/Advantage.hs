module Training.Advantage where

import Game
import Training.Data
import Training.Config


gAE :: TrainingConfig -> Trajectory -> ([Float], [Float])
gAE config t =
    let
        nextStep
            (Transition _ _ s' r terminal player _ _ _ v v')
            (a', advs, returns) =
            let
                m = if terminal then 0 else 1
                c = if player == currentPlayer s'
                    then 1
                    else -1

                delta = r + gamma config * v' * m * c - v

                adv = delta
                    + gamma config * lambda config * a' * m * c

            in
                (adv, adv:advs, (adv+v):returns)

        (_, advantages, returns) =
            foldr nextStep (0, [], []) t
    in
        (advantages, returns)