# Shared memory across agent sessions

## Status

Implemented. The [Hindsight skill](../skills/hindsight-homelab/SKILL.md)
contains the current procedure. This record summarises the original design
and the subsequent change to keep deployment settings private.

## Context

Agents working across repositories repeatedly encountered the same tooling
problems. Keeping instructions in a single infrastructure checkout made
them unavailable to sessions working elsewhere. Copying instructions into
every repository risked inconsistent updates.

## Decision

Package the client workflow as a reusable skill. Use a shared bank within
a single trust boundary. Tag memories by repository, tool and host where
relevant. Separate facts and failure reports from deliberately approved
directives because directives influence future reflections.

Read matching entries before writing. This reduces duplicate entries but
cannot prevent concurrent writers from racing. Revisit atomic deduplication
if the frequency of collisions warrants it.

## Consequences

Sessions can reuse knowledge without checking out another repository.
A shared bank also widens the impact of erroneous entries. Restrict writes,
review directives and use separate banks where access or behaviour differs.
Use the agent runtime for live coordination.

The original implementation tied the workflow to one installation. The
public skill now takes its connection settings from private configuration.
Keep endpoint addresses, deployment inventories and operational access
details out of the public record and generated artefacts.
