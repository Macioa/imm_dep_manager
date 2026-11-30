# How it works

1. Mix loads the app's config.
2. Mix evaluates this library's `mix.exs`, which reads `config :imm_queue, queues_and_streams`.
3. It declares the packages those queues need.
4. `imm_queue` compiles the configured handlers whose packages are present.

## Limits

- Must be a git or path dependency. A Hex package's dependencies are fixed when published.
- Reads `config.exs` and files it imports, not `runtime.exs`.
- `mix.lock` changes with the config.
- Unused packages stay on disk until `mix deps.clean --unused`. Fresh releases don't include them.

## Why `runtime: false`

Otherwise this app would still require a removed package at startup. `imm_queue` starts whichever are present.
