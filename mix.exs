defmodule ImmQueueDepManager.MixProject do
  use Mix.Project

  @handlers %{
    oban: [{:oban, "~> 2.19"}],
    sqs: [{:broadway_sqs, "~> 1.0"}],
    rabbitmq: [{:broadway_rabbitmq, "~> 0.8"}],
    google_pubsub: [{:broadway_cloud_pub_sub, "~> 0.9 or ~> 1.0"}, {:goth, "~> 1.4"}],
    kafka: [{:broadway_kafka, "~> 0.7"}]
  }
  @default_handlers %{logstream: :kafka}

  def project, do: [app: :imm_queue_dep_manager, version: "0.1.0", elixir: "~> 1.18", deps: deps()]
  def application, do: []

  # Mix loads the app's config before this file
  defp deps do
    :imm_queue
    |> Application.get_env(:queues_and_streams, [])
    |> Enum.map(&(&1[:handler] || @default_handlers[&1[:type]]))
    |> Enum.uniq()
    |> Enum.flat_map(&Map.get(@handlers, &1, []))
  end
end
