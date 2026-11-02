---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A21
---
# A21 · a barrel beside a listed file

Given a step whose `files:` lists `…/deck_form_bloc/deck_form_bloc.dart`, when its agents change `…/deck_form_bloc/barrel.dart`, then the check gate reports no `outside_files`. A `barrel.dart` in another bloc's directory, or in a parent or child directory of a listed file, is still reported, and so is any other unlisted file beside a listed one.

## Decisions

D23.
