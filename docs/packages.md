# What each setting fetches

| Setting | Packages |
|---|---|
| `handler: :phoenix_pubsub` | None |
| `run_on: :dedicated_phoenix` | `dns_cluster` |
| `handler: :oban` | `oban`, `jason` |
| `run_on: :cluster`, not `durability: :memory` | `ra` |
| `handler: :sqs` | `broadway`, `broadway_sqs`, `req`, `jason` |
| `handler: :rabbitmq` | `broadway`, `broadway_rabbitmq` |
| `handler: :google_pubsub` | `broadway`, `broadway_cloud_pub_sub`, `goth`, `jason` |
| `handler: :service_bus`, on servers or a container app | `broadway`, `amqp10_client`, `req` |
| `handler: :kafka`, `type: :logstream` | `broadway`, `broadway_kafka` |
| `process_on: [id: :lambda]` (the env's config) | `req`, `jason` |
| `process_on: [id: :cloud_run]` (the env's config) | `bandit`, `plug`, `jason` |
| `:sqs`, every channel off the server | `req`, `jason`, `aws_credentials` (no `broadway*`) |
| `:google_pubsub`, every channel off the server | `goth`, `req`, `jason` (no `broadway*`) |

`process_on` is read from the config for the current `MIX_ENV`, so `MIX_ENV=prod mix deps.get` can fetch fewer packages than dev. Unlisted channels run on the server.

Each brings its own dependencies. Versions are in [mix.exs](../mix.exs).

## App packages

`config :imm_dep_manager, packages: [{:phoenix, "~> 1.8"}, ...]` declares those packages for the app.
They can be grouped by app, which tells imm_release_manager which app declares each one:
`packages: [my_app: [{:ecto_sql, "~> 3.13"}], my_app_web: [{:phoenix, "~> 1.8"}]]`.
All of them are declared, unless `IMM_DEP_PACKAGES` names some (set by imm_release_manager for one
component's build): then only those are fetched and compiled. `IMM_DEP_PACKAGES=","` declares none.

