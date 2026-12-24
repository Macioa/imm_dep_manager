defmodule ImmDepManager.DepsTest do
  # Each case writes a throwaway host app whose config.exs drives this library's mix.exs,
  # then reads the packages Mix sees with `mix deps`. Nothing is fetched.
  use ExUnit.Case, async: true

  @root Path.expand("..", __DIR__)

  defp declared(config, env \\ [], env_configs \\ %{}) do
    dir = Path.join(System.tmp_dir!(), "imm_dep_manager_#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(dir, "config"))
    File.write!(Path.join(dir, "mix.exs"), mix_exs())
    File.write!(Path.join(dir, "config/config.exs"), "import Config\n" <> config)
    Enum.each(env_configs, fn {name, body} -> File.write!(Path.join(dir, "config/#{name}.exs"), "import Config\n" <> body) end)
    {out, 0} = mix(["deps"], cd: dir, env: env, stderr_to_stdout: true)
    File.rm_rf!(dir)

    out
    |> String.split("\n")
    |> Enum.flat_map(&dep_name/1)
    |> Enum.reject(&(&1 == :imm_dep_manager))
    |> MapSet.new()
  end

  defp dep_name("* " <> rest), do: [rest |> String.split(" ") |> hd() |> String.to_atom()]
  defp dep_name(_), do: []

  defp mix_exs do
    """
    defmodule Host.MixProject do
      use Mix.Project
      def project, do: [app: :host, version: "0.1.0", deps: [{:imm_dep_manager, path: #{inspect(@root)}}]]
    end
    """
  end

  defp mix(args, opts) do
    case :os.type() do
      {:win32, _} -> System.cmd("cmd", ["/c", "mix" | args], opts)
      _ -> System.cmd("mix", args, opts)
    end
  end

  @packages ~s(config :imm_dep_manager, packages: [{:jason, "~> 1.4"}, {:plug, "~> 1.16"}, {:req, "~> 0.5"}]\n)

  describe "queues (unchanged)" do
    test "no config declares nothing" do
      assert declared("") == MapSet.new()
    end

    test "queue handlers declare their packages" do
      assert declared(~s(config :imm_queue, queues_and_streams: [[id: "e", type: :queue, handler: :oban]])) ==
               MapSet.new([:oban, :jason])
    end

    test "clustered pubsub declares ra; dedicated_phoenix declares dns_cluster" do
      config = ~s(config :imm_queue, queues_and_streams: [[id: "e", type: :queue, run_on: :cluster], [id: "f", type: :queue, run_on: :dedicated_phoenix]])
      assert declared(config) == MapSet.new([:ra, :dns_cluster])
    end
  end

  describe "packages" do
    test "every package by default (dev, full server)" do
      assert declared(@packages) == MapSet.new([:jason, :plug, :req])
    end

    test "IMM_DEP_PACKAGES declares only those (one component's build)" do
      assert declared(@packages, [{"IMM_DEP_PACKAGES", "plug,jason"}]) == MapSet.new([:plug, :jason])
    end

    test "packages grouped by app declare the same packages, each once" do
      grouped =
        ~s(config :imm_dep_manager, packages: [my_app: [{:jason, "~> 1.4"}, {:req, "~> 0.5"}], my_app_web: [{:plug, "~> 1.16"}, {:jason, "~> 1.4"}]]\n)

      assert declared(grouped) == MapSet.new([:jason, :plug, :req])
      assert declared(grouped, [{"IMM_DEP_PACKAGES", "plug"}]) == MapSet.new([:plug])
    end

    test "a package with options only is one package, not a group" do
      config = ~s(config :imm_dep_manager, packages: [{:jason, "~> 1.4"}, {:my_lib, path: "../my_lib"}]\n)
      assert :my_lib in declared(config)
    end

    test "an empty selection (\",\") declares no package" do
      assert declared(@packages, [{"IMM_DEP_PACKAGES", ","}]) == MapSet.new()
    end

    test "queue packages still come with their queues" do
      config = @packages <> ~s(config :imm_queue, queues_and_streams: [[id: "e", type: :queue, handler: :oban]])
      assert declared(config, [{"IMM_DEP_PACKAGES", "plug"}]) == MapSet.new([:plug, :oban, :jason])
    end
  end

  describe "process_on" do
    @imports ~S|
import_config "#{config_env()}.exs"
|
    @envs %{"dev" => "", "test" => "", "prod" => ""}

    defp shaken(queues, prod) do
      config = ~s(config :imm_queue, queues_and_streams: #{queues}) <> @imports
      declared(config, [{"MIX_ENV", "prod"}], Map.put(@envs, "prod", ~s(config :imm_queue, process_on: #{prod})))
    end

    @sqs ~s([[id: "orders", type: :queue, handler: :sqs]])
    @pubsub ~s([[id: "orders", type: :queue, handler: :google_pubsub]])

    test "absent: dev keeps the server packages" do
      config = ~s(config :imm_queue, queues_and_streams: #{@sqs}) <> @imports
      assert declared(config, [], @envs) == MapSet.new([:broadway, :broadway_sqs, :req, :jason])
    end

    test "sqs on lambda drops broadway, keeps what publishing needs" do
      assert shaken(@sqs, "[orders: :lambda]") == MapSet.new([:req, :jason, :aws_credentials])
    end

    test "service_bus keeps its packages on a container app" do
      bus = ~s([[id: "orders", type: :queue, handler: :service_bus]])
      packages = MapSet.new([:broadway, :amqp10_client, :req])
      assert shaken(bus, "[orders: :container_app]") == packages
      assert shaken(bus, "[]") == packages
    end

    test "google_pubsub on cloud_run keeps goth and adds bandit and plug" do
      assert shaken(@pubsub, "[orders: :cloud_run]") == MapSet.new([:goth, :req, :jason, :bandit, :plug])
    end

    test "one channel still on the server keeps broadway" do
      queues = ~s([[id: "orders", type: :queue, handler: :sqs], [id: "mail", type: :queue, handler: :sqs]])
      assert shaken(queues, "[orders: :lambda]") == MapSet.new([:broadway, :broadway_sqs, :req, :jason])
    end

    test "explicit server keeps broadway" do
      assert shaken(@sqs, "[orders: :server]") == MapSet.new([:broadway, :broadway_sqs, :req, :jason])
    end

    test "only the prod config shakes; dev with the same files keeps broadway" do
      config = ~s(config :imm_queue, queues_and_streams: #{@sqs}) <> @imports
      envs = Map.put(@envs, "prod", "config :imm_queue, process_on: [orders: :lambda]")
      assert declared(config, [], envs) == MapSet.new([:broadway, :broadway_sqs, :req, :jason])
    end

    test "lambda on a non-broker handler adds req and jason" do
      assert shaken(~s([[id: "orders", type: :queue, handler: :oban]]), "[orders: :lambda]") == MapSet.new([:oban, :req, :jason])
    end
  end
end
