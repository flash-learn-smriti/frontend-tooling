---
tags:
  - spec-note
topic: agentctl_constraints
kind: behaviour
id: A3
---
# A3 · plan-check checks upgrade: against the pubspec, in plan order

Given [[specs/agentctl_constraints/notes/package_baseline|PackageBaseline]] of `demo` with `deps: {collection, fpdart, local}` and `constraints: {collection: ^1.19.0, fpdart: ^1.2.0}` (`local` a path entry), every message prefixed with the step's path:

- `upgrade: ["fpdart:^1.3.0"]` → no issue.
- `upgrade: ["fpdart:>=1.2.0 <2.0.0"]` → `deps: upgrade: fpdart is already ^1.2.0 in demo` (semantically equal).
- `upgrade: ["dartz:^0.10.0"]` → `deps: demo does not depend on dartz`.
- `upgrade: ["local:^1.0.0"]` → `deps: upgrade: demo does not depend on local from pub.dev`.
- Step 01-01 upgrades `fpdart:^1.3.0` and step 01-02 upgrades `fpdart:^1.3.0` → 01-02: `already ^1.3.0`. Step 01-01 adds `equatable:^2.0.0` and 01-02 upgrades `equatable:^2.0.5` → no issue. Step 01-01 removes `fpdart` and 01-02 upgrades it → 01-02: `does not depend on fpdart`.
- `add: ["fpdart:^1.3.0"]` → `deps: demo already depends on fpdart; change its constraint with upgrade:`; a rejected add leaves the stored constraint as it was.
- An upgrade entry without a constraint (`upgrade: [fpdart]`) gives no state issue: the shape rule reports it.

Equality is `sameConstraint`: `^1.9.0` equals `>=1.9.0 <2.0.0`, `^0.3.0` equals `>=0.3.0 <0.4.0`, `1.9.0` equals `>=1.9.0 <=1.9.0`; `^1.9.0` differs from `^1.9.1` and from `1.9.0`; text that `VersionConstraint.parse` rejects is compared trimmed (`" ^x "` equals `^x`).

## Decisions

D6, D7, D15.
