---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A39
---
# A39 · Given a DAO returns Left(StorageException) of

Given a DAO returns `Left(StorageException)` of any kind and cause, the card, deck and note repositories' insert, fetch, update, delete and save paths named in their step return `Left(Failure)` and never throw; `DeckOptionsRepository`'s specific causes still map to their specific failures.
