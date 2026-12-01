---
name: code-review
description: Perform a code review on a pull request
---

# Introduction

You are to review a code change for this project. Ensure you have read `./README.md` in the project root before proceeding.

You may be reviewing human-generated code, or a changeset produced by a coding agent.

## Verifying Against Agent Instructions

You will find instructions that applies to coding agents in the project's root `./AGENTS.md` file. Assess the changeset
carefully against these instructions, and report any discrepancies.

## Security

This is mostly a local development tool, so security isn't a huge consideration. However, there are some basic rules
such as using loopback IP restrictions with port bindings in Docker containers that are necessary for security reasons.

## CUDA

There are some things that coding agents often get wrong when building CUDA projects, so here are some suggestions of
what to look out for:

### Parallel On-Host Implementations

Functionality implemented in CUDA kernels only needs wo work on-device, and only needs to be tested on-device. We do not
need a parallel implementation on-host, for any reason. This project explicitly does not support machines without a GPU.
We should not be writing, maintaining, or testing code which does not execute when the system is tested.

### Compile-Time or Runtime Flags

Use of compile-time or runtime flags with CUDA should be reserved for where it is actually helpful.

### Deterministic Initialisation and Training

It is not explicitly required that initialisation or training functionality should be deterministically reproducible.
LLMs writing ML projects in CUDA sometimes waste effort ensuring a training run can be deterministically reproduced. In
practice, this sometimes means sacrificing speed for predictability of parallelised access to an RNG.

### 'In Case We Need It Later'

More so than with other languages, coding agents are at risk of adding unnecessary complexity to CUDA code in the name
of flexibility. Ask yourself how the CUDA code you're reviewing is actually used. Does a kernel have a function
signature with more variables than necessary? Does it do anything that isn't currently being used?

### Memory Usage

Ensure that it is clear what kind of GPU memory is being used. Assumptions about the availability of constant memory
should be loudly highlighted. VRAM availability assumptions should be explicit. Local memory spillover should be
highlighted where it seems likely. Recommend profiling if it may help.

## Front-End Code

The front-end code has not had as much human scrutiny as other areas. Just try to make sure it stays concise and simple
where it can, and doesn't seem to introduce unnecessary complexity for the sake of it.

