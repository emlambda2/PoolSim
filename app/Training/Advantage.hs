module Training.Advantage where

import Training.Data
import Training.Config


gAE :: TrainingConfig -> Trajectory -> ([Float], [Float])
gAE config trajectory =
    let
        nextStep tr (a', advs, returns) =
            let
                r = reward tr
                v = valueEstimate tr
                v' = nextValueEstimate tr

                m = if terminal tr then 0 else 1

                delta = r + gamma config * v' * m - v

                adv = delta + gamma config * lambda config * a' * m

            in
                (adv, adv : advs, (adv + v) : returns)

        (_, advantages, returns) =
            foldr nextStep (0, [], []) trajectory

    in
        (advantages, returns)