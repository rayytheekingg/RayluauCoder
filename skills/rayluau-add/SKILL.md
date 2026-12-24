---
name: rayluau-add
description: Add RayluauCoder script templates and their requirements to a Rojo project
argument-hint: <template...> [project folder]
disable-model-invocation: true
---

Add templates from these arguments: `$ARGUMENTS`

1. If no template was named, run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/run" add --list` and ask which ones to add.
2. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/run" add <names> --project "<folder>"`. The folder defaults to the current one. Required modules and the server bootstrap come along. Existing files are kept; use `--force` only if the user asks to overwrite.
3. Read the header of each added file. Tell the user which example IDs, tags, attributes or tools they still need to set up.
4. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/run" check "<folder>"` and report the result exactly.

Do not say the code was tested in Roblox Studio.
