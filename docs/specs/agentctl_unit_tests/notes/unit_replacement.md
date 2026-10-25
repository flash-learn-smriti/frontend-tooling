---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: rule
---
# unit replacement

How an end-to-end case is retired: its behaviour is pinned first by something faster, then the
case is deleted in a step that names both.

## Facts

- A replacement is one of: a new unit case of this plan (written `CC-SS: <case name>`), an
  existing test (`<file>: <case name>`), or a smoke case (`smoke: <file>`). One unit case may
  replace several end-to-end cases that pin the same thing; one end-to-end case may need several
  unit cases.
- Every unit step ends with **Replaces**: the end-to-end cases it covers, by their file under
  `test/e2e/` (after chain 02) and their full name (`group` + ` ` + `test`). The test-writer reads
  those cases for the setup and the expected values, then writes the unit case without their
  fixture.
- The unit steps are `tdd: characterize`: every case passes on today's code. A case that fails is
  a finding (a bug or a wrong expectation), never a reason to change `lib/`.
- The deletion steps (13-01 to 13-04) delete whole files and carry a table
  `| End-to-end case | Replacement |` with one row per case (A25).

## Decisions

D2, D3, D22.
