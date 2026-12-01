# Drone design

[@todo very brief introduction that the point of the project is to design a drone. say it's going to be a quadcopter or hexacopter design]

## Running Project

[@todo instructions on how to spin up the project with a  make command, and a url like http://127.0.0.1:8090 or whatever is appropriate]

## Project Workflow

[@todo at present i think we've only got 'put a description of a simple shape, agentic translation to cad thingy, compile deterministically to some kind of thing, look at it in a browser? is that true??]

## Containers

[@todo an inventory of containers with a very brief description of each one. title, main technologies used, what it's for etc]

### Web container
[@todo flesh out this example as explained above, then put the others.]

The workbench shows a stationary 20 mm cube. The [design notes](designs/parts/cube.md) describe its shape and placement.


## Contributing

### Changing the Design

[@todo brief description of how to change the design, which i think means editing some markdown then giving a specific kind of prompt to an agent? put an example of such a prompt here]

## Pull request reviews

Although much of the development is happening with Codex, Deepseek is built into Github and can perform a code review on request.

DeepSeek reviews a pull request only when a repository collaborator comments `/review` in the PR conversation. Use `/ask "What changes for the user?"` for a focused question about the diff.

Edit the [code review checklist](.agents/skills/code-review/SKILL.md) to change what DeepSeek checks. Reviews use the checklist and `AGENTS.md` from the `master` branch.
