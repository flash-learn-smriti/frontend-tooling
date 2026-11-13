---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A4
---
# A4 · Given a tree with a file

Given a tree with a file, a directory and a symlink, then `type` answers
`file`/`directory`/`notFound`, and `link` only with `followLinks: false`; `list(dir)`
returns its entries with their types sorted by path, `recursive: true` descends;
`list` of a missing directory is a `Left`; `stat` gives type, mtime and size and
`setModified` changes the mtime.
