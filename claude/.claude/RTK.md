# RTK

A hook rewrites shell commands to their token-optimized form (`git status` becomes `rtk git status`). Nothing to do.

- `rtk proxy <cmd>` runs a command raw, unfiltered. Use it only when filtered output hides what you need.
- `rtk gain` shows token savings; `rtk discover` lists missed rewrites.
