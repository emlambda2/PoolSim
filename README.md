# Pool Simulation and Reinforcement Learning

A physics-based 8-ball pool simulator and reinforcement learning framework implemented in Haskell. The project includes a physics engine, game logic, a Gloss graphical interface, and an RL environment for training PPO agents to play pool. Supports both human-versus-agent gameplay and agent-versus-agent evaluation.

## Project Structure

- `Physics.hs` - 2d equations of motion and collision handling
- `Game.hs` - 8-ball rules, game state management
- `Main.hs` - PPO training driver
- `Gui.hs` - GUI for human interaction with trained models
- `Documentation/` - Relevant documentation and notes taken during the completion of this project
- `Environment/Interface.hs` - Functions to facilitate interaction between training and pool environment
- `Models/` - PPO actor and critic implementations, data processing and encoding
- `Training/` - PPO training, rollout collection, and checkpoint management
- `Tests/Evaluation.hs` - Utility for evaluating two trained actors against each other

## Requirements

The project requires:
- GHC and Cabal
- Haskell dependencies specified in the Cabal project file
- LibTorch (CPU version for the training environment)
- Gloss

Build the project from its root directory:

```bash
cabal build
```

## Training

From the project root, run:

```bash
cabal run poolSim
```

Training configuration is defined in `Training/Config.hs` and can be adjusted. Training checkpoints and final model parameters are saved in the configured checkpoint directory.

## Graphical Interface

The GUI uses Gloss to render the pool table and handle user input.

Launch the GUI from the project root using the GUI executable:

```bash
cabal run poolSim-gui
```

## Evaluating Two Trained Agents

`Tests/Evaluation.hs` provides functionality for running matches between two trained PPO actors.

The evaluation reports:
- Number of wins for each actor
- Number of draws
- Number of games reaching the action limit
- Win rates
- Average number of actions per game

### Running the evaluation

From the project root, start the executable's GHCi environment:

```bash
cabal repl exe:poolSim
```

In GHCi, load the evaluation module and configure the checkpoint paths:

```haskell
:set -fobject-code -O2
:reload

import Tests.Evaluation
import qualified Game as G

let actorA = "path/to/actorA.pt"
let actorB = "path/to/actorB.pt"
```

Run the evaluation:

```haskell
evaluateActors G.FastPhysics 20 Nothing actorA actorB
```

The arguments are:

```haskell
evaluateActors physicsMode numberOfGames actionLimit actorAPath actorBPath
```

- `physicsMode` — Physics mode used during evaluation (`G.FastPhysics` or `G.PrecisePhysics`).
- `numberOfGames` — Number of matches to play.
- `actionLimit` — Maximum number of actions per game. `Nothing` means no action limit.
- `actorAPath` — Path to the first actor checkpoint.
- `actorBPath` — Path to the second actor checkpoint.
