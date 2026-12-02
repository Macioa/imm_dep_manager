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
| `handler: :kafka`, `type: :logstream` | `broadway`, `broadway_kafka` |

Each brings its own dependencies. Versions are in [mix.exs](../mix.exs).
