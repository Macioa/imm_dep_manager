defmodule ImmDepManager.MixProject do
  use Mix.Project

  @default_handler %{queue: :phoenix_pubsub, pub_sub: :phoenix_pubsub, logstream: :kafka}

  def project, do: [app: :imm_dep_manager, version: "0.0.3", elixir: "~> 1.18", deps: deps()]
  def application, do: []

  # runtime: false, or this app would still list a removed dependency as required at startup.
  # imm_queue starts whichever of them are present.
  defp deps do
    # Mix loads the app's config before it evaluates this file
    channels = Application.get_env(:imm_queue, :queues_and_streams, [])
    # The env config (imported by config.exs) sets it per MIX_ENV; unlisted channels run on the server
    process_on = Application.get_env(:imm_queue, :process_on, [])
    placed = Enum.map(channels, &{handler(&1), placement(&1, process_on)})

    queue_deps =
      (placed |> Enum.group_by(&elem(&1, 0), &elem(&1, 1)) |> Enum.flat_map(&placed_deps/1)) ++
        Enum.flat_map(placed, &process_on_deps(elem(&1, 1))) ++ Enum.flat_map(channels, &run_on_deps(&1[:run_on]))

    queue_deps =
      queue_deps
      |> Enum.uniq()
      |> Enum.map(fn {name, requirement} -> {name, requirement, runtime: false} end)

    # A package the app declares itself wins over the same queue package
    packages = packages()
    Enum.reject(queue_deps, &List.keymember?(packages, elem(&1, 0), 0)) ++ packages
  end

  # The app's packages (config :imm_dep_manager, packages: [...]), all of them by default.
  # imm_release_manager sets IMM_DEP_PACKAGES to the packages one component's code reaches,
  # so its build fetches and compiles only those. No package at all is "," (Windows drops
  # an empty variable).
  defp packages do
    all = :imm_dep_manager |> Application.get_env(:packages, []) |> flat()

    case System.get_env("IMM_DEP_PACKAGES") do
      nil -> all
      names -> Enum.filter(all, &(Atom.to_string(elem(&1, 0)) in String.split(names, ",", trim: true)))
    end
  end

  # Options a dependency can carry: {:app, github: ...} is one package, not a group
  @dep_options ~w(git github path branch tag ref submodules sparse depth only runtime override optional app env compile manager system_env targets hex repo organization)a

  # packages: [{:phoenix, "~> 1.8"}, ...], or grouped by app, which tells imm_release_manager
  # which app declares each package: packages: [my_app: [{:ecto_sql, "~> 3.13"}], my_app_web: [...]]
  # The first declaration of a package wins.
  defp flat(packages) do
    if grouped?(packages),
      do: packages |> Enum.flat_map(&elem(&1, 1)) |> Enum.uniq_by(&elem(&1, 0)),
      else: packages
  end

  defp grouped?([_ | _] = packages), do: Enum.all?(packages, &group?/1)
  defp grouped?(_), do: false

  defp group?({app, [_ | _] = deps}) when is_atom(app),
    do: Enum.all?(deps, &(is_tuple(&1) and tuple_size(&1) in [2, 3] and elem(&1, 0) not in @dep_options))

  defp group?(_), do: false

  # Clustered phoenix_pubsub entries are copied to several servers, with ra
  defp handler(entry) do
    delivery = entry[:delivery] || []

    if entry[:type] != :logstream and entry[:handler] in [nil, :phoenix_pubsub] and entry[:run_on] == :cluster and
         delivery[:durability] != :memory,
       do: :ra,
       else: entry[:handler] || @default_handler[entry[:type]]
  end

  # process_on: [orders: :lambda]; queue ids are strings in queues_and_streams
  defp placement(entry, process_on) do
    id = to_string(entry[:id])
    Enum.find_value(process_on, :server, fn {key, place} -> to_string(key) == id && place end)
  end

  defp process_on_deps(:lambda), do: [{:req, "~> 0.5"}, {:jason, "~> 1.4"}]
  defp process_on_deps(:cloud_run), do: [{:bandit, "~> 1.6"}, {:plug, "~> 1.16"}, {:jason, "~> 1.4"}]
  defp process_on_deps(_), do: []

  # A broker whose channels all run off the server (functions consume) keeps only its publish client
  defp placed_deps({handler, places}) do
    if handler in [:sqs, :google_pubsub] and Enum.all?(places, &(&1 != :server)),
      do: publish_deps(handler),
      else: handler_deps(handler)
  end

  defp publish_deps(:sqs), do: [{:req, "~> 0.5"}, {:jason, "~> 1.4"}, {:aws_credentials, "~> 1.0"}]
  defp publish_deps(:google_pubsub), do: [{:goth, "~> 1.4"}, {:req, "~> 0.5"}, {:jason, "~> 1.4"}]

  defp run_on_deps(:dedicated_phoenix), do: [{:dns_cluster, "~> 0.2"}]
  defp run_on_deps(_), do: []

  defp handler_deps(:oban), do: [{:oban, "~> 2.19"}, {:jason, "~> 1.4"}]
  defp handler_deps(:ra), do: [{:ra, "~> 3.3"}]
  defp handler_deps(:sqs), do: [{:broadway, "~> 1.2"}, {:broadway_sqs, "~> 1.0"}, {:req, "~> 0.5"}, {:jason, "~> 1.4"}]
  defp handler_deps(:rabbitmq), do: [{:broadway, "~> 1.2"}, {:broadway_rabbitmq, "~> 0.8"}]

  defp handler_deps(:google_pubsub),
    do: [{:broadway, "~> 1.2"}, {:broadway_cloud_pub_sub, "~> 0.9 or ~> 1.0"}, {:goth, "~> 1.4"}, {:jason, "~> 1.4"}]

  # On a container app the worker takes its messages itself, so this is all of them wherever they run
  defp handler_deps(:service_bus), do: [{:broadway, "~> 1.2"}, {:amqp10_client, "~> 4.3"}, {:req, "~> 0.5"}]
  defp handler_deps(:kafka), do: [{:broadway, "~> 1.2"}, {:broadway_kafka, "~> 0.7"}]
  # Unknown handlers are refused by imm_queue at startup
  defp handler_deps(_), do: []
end
