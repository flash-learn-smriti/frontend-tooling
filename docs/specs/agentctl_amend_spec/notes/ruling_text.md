---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: term
---
# ruling text

The text a red-fix and the implementer get for a ruling, built from one `disputes.json` entry `{dispute, ruling, amendment?}` by `rulingText`.

Where it lives: `tool/agentctl/lib/src/chain/presentation/phases/ruling_text.dart`, `rulingText` and `correctedNote`.

## Facts

- The base is today's text, exactly: `**<verdict>** (<authority>): <reasoning>` + a blank line + `<instructions>`, with a missing value rendered empty.
- With an `amendment`, a blank line and ``**Amendment** (`<sha8>`): <summary>`` follow, `<sha8>` being the first 8 characters of its sha.
- A gate dispute's entry, whose `dispute` names its `gate`, gives the red or check ladder its ruling text; green never reads one.
- `correctedNote` is `The test has been corrected accordingly.`. The green brief appends it after a blank line when a red-fix ran for the entry: verdict `test_wrong`, or `spec_wrong` with an `amendment`.

## Decisions

D12.
