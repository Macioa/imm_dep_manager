# ImmQueueDepManager

Fetches only the dependencies your [ImmQueue](https://github.com/Macioa/imm_queue) config uses.

## Install

```elixir
# mix.exs
{:imm_queue, github: "Macioa/imm_queue", branch: "master"},
{:imm_queue_dep_manager, github: "Macioa/imm_queue_dep_manager", branch: "master"}
```

## Use

1. Change a queue in `config.exs`.
2. `mix deps.get`

```elixir
[id: "emails", type: :queue, workers: [MyApp.SendEmail]]                   # fetches nothing
[id: "emails", type: :queue, workers: [MyApp.SendEmail], handler: :oban]   # fetches oban
```

`mix.exs` doesn't change.

## More

- [How it works](docs/how_it_works.md)
- [What each setting fetches](docs/packages.md)
- [For LLMs](llms.txt)
