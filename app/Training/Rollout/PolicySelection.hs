module Training.Rollout.PolicySelection where

import Models.Actor
import Training.Data

selectActor :: Actor -> Actor -> PolicySource -> Actor
selectActor online _ Online = online
selectActor _ adversary Adversary = adversary