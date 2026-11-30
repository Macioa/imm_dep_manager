# ImmQueueDepManager

Fetches the dependencies `imm_queue`'s config needs, and no others. Use both together:

```elixir
{:imm_queue, "~> 0.1"},
{:imm_queue_dep_manager, github: "..."}
```

After a handler change in the config: `mix deps.get`.

- Must be a git or path dependency. A Hex package's dependencies are fixed when published.
- Reads `config.exs`, not `runtime.exs`.
- `mix deps.clean --unused` deletes what the last config left behind.
