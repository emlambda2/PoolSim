# Haskell Pool RL Notes

This is a notes document created for the purposes of planning architechture and design of
learning agent. It's divided into sections:

- Hasktorch
    - Notes about using hasktorch, the ML tensorflow library
    - Many notes taken from looking at examples from the official documentation:
        - documentation: `https://github.com/hasktorch/hasktorch/tree/master`
        - examples: `https://github.com/hasktorch/hasktorch/tree/master/examples`
- Interfacing with Pool Physics Engine
    - Notes about interfacing with the pool simulator
    - Probably need to work closely with Emma on this stuff
- PPO Implementation
    - Notes about the specifics of implementing PPO
    - Some of the specific details of the algorithm may change due to the adversarial nature of pool. Worth spending some thought on!

## Hasktorch

### Architecture Design and Network Instantiation

Hasktorch uses `mlpspec` to define the expected architecture and `mlp` to implement it. For example:

```hs
spec = MLPSpec 4 10 10 4
```

The 4 10 10 4 represents the neural net dimensions. 4 input, 2 hidden layers size 10, and 4 output.

The actual network is created with `mlp`:

```hs
data MLP = MLP
  { l0 :: Linear,
    l1 :: Linear,
    l2 :: Linear
  }
  deriving (Generic, Show)
```

You can also construct the MLP with

```hs
model <- sample spec
```

### Forward Function

This is an example taken from the hasktorch official examples: `https://github.com/hasktorch/hasktorch/tree/master/examples/iris-classification`

```hs
mlp :: MLP -> Tensor -> Tensor
mlp MLP {..} input =
  softmax (Dim 1)
    . linear l2
    . relu
    . linear l1
    . relu
    . linear l0
    $ input
```

The `.` are compose functions, hence this working backwards. The `$` functions as parenthesizing the rest of the line. `softmax` converts the output to a probability distribution scaled by the output vector.

It's kind of a nice pattern may be helpful to use. It's pretty clear and concise when you understand the parts.


### Optimizer Stuff

In the training loop of the hasktorch iris example: `https://github.com/hasktorch/hasktorch/tree/master/examples/iris-classification` we see how the optimizer gets used:

```hs
trainLoop ::
  (Optimizer o, MonadIO m)
  => MLP
  -> o
  -> ListT m (Tensor, Tensor)
  -> m MLP
```

Optimizer is a typeclass that has several built in implementations in hasktorch. 

The model is put in the Monadic context IO which allows it to make use of this pattern:

```hs
(newParam, _) <-
  liftIO $ runStep model optimizer loss 1e-2
```

Honestly this stuff is a bit confusing will probably need to reference the examples as I create this.
`https://github.com/hasktorch/hasktorch/tree/master/examples`

### Data Processing Stuff

Data will need to be converted to tensors for the hasktorch tensorflow. ChatGPT gives this example for a random RL simulator to tensor conversion:

```hs
toTensor :: EnvState -> Tensor
toTensor state =
  asTensor
    [[ positionX state
     , positionY state
     , velocityX state
     , velocityY state
     ]]
```

The shape is [1,4], where 1 represents a batch containing 1 element and 4 represents the 4 features.

We will also probably want data representing a *transition*. Since RL algorithms learn
from transitions, state action -> state, grouping this as a single data type seems natural
for use in the RL agent.

One example transition data given by GPT:

```hs
data PolicyTransition s a = PolicyTransition
  { observation :: s
  , actionTaken :: a
  , reward      :: Float
  , nextObs     :: s
  , terminated  :: Bool
  , truncated   :: Bool
  , oldLogProb  :: Float
  , valueEst    :: Float
  }
```

## Interfacing with Pool Physics Engine

### Calls to Simulator

The agent will need to interface with the simulator to generate trajectories. This happens during training, evaluation, and generally running. The models output (what is given to the simulator) is given in the form:

```hs
data Action = Shoot (Float, Float) | PlaceCueBall (Float, Float)
```

For training and use of the agent, it will likely require instantiating a pool game at the start of trajectories and running the appropriate API calls from `Game.hs` in the training loop. It needs:

- Next state
- Termination Boolean

Because PPO uses a policy network to make decisions, it outputs a probability distribution over the action space. We will need to use this probability distribution to actually *select* an action to be sent to the simulator when taking trajectories.

It may be useful to define an experience collector file which manages the interaction between the agent and the environment. This separates the concerns of the agent and training implementation with the actual interaction of the agent with the enviroment.

### Efficient Sampling

Because there will need to be a *lot* of training samples, it's important that trajectories can be generated efficiently. It's likely that this will require generation of samples in parallel while batch training loss occurs. This will need to be a careful consideration.

## RL Stuff

### The RL Elements

#### Objective

Learn to competitively play pool, making as many shots in a row of the matching color
and avoiding hitting the 8 ball until its the only ball left. Win as fast as possible.

#### States

- Ball x,y positions
- Ball colors
- Ball in pocket boolean (Whether or not a ball has been
pocketed or is still on the table). 
- Ball in hand boolean (whether or not the white ball
is placeable by the agent).
- Agent Color

#### Actions

- Place Ball x,y
- Ball x,y velocity

#### Reward

- (+50) for pocketing matching ball
- (-10) for pocketing non-matching ball
- (-1000) for pocketing 8-ball when any other matching balls aren't pocketed
- (+1000) for pocketing 8-ball when all other matching balls are pocketed
- (-100) for scratching
- (-5) for step

#### Episode Termination

- Game over
- n shots pass (parameter)

### PPO Implementation

#### Actor

The actor is the main network for PPO which implements a neural network to learn a policy.
The actor is used to create trajectories which are then evaluated by the critic.
Because the actor learns a policy, it can handle continuous actions.

#### Critic

The critic is the secondary network used to aid in training of the actor. It learns the value
of a state and then helps generate the actors return value. It can be trained in parallel
and independently of the actor.

#### PPO Stuff

PPO seeks to avoid situations in which small steps in the parameter-space cause large losses
in the policy space. It does this by using the advantage function which estimates the  relative value of a policy and chooses the max of the advantage between a regular update and a clipped
policy update.

#### Training Loop

#### Modifications

Because this is an adversarial model, we want to symbolize that ending its turn will result
in the opponent having a turn. The suggested change is such that in the advantage function
calculation, the estimated value of the final state V(S) depends on the player turn.

- If it's still the model turn, it remains gamma^t * V(S)
- If it's the opponent's turn, it becomes -1 * gamma^t * V(flipped(S))
    - Where flipped(S) flips the agents color