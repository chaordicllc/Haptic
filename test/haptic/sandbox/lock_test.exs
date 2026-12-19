defmodule Haptic.Sandbox.LockTest do
  use ExUnit.Case

  alias Haptic.Sandbox.Lock

  setup do
    temp_dir = System.tmp_dir() <> "/lock-test-#{System.unique_integer([:positive])}"
    File.mkdir_p!(temp_dir)

    on_exit(fn ->
      if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
    end)

    %{sandbox_path: temp_dir}
  end

  describe "acquire/3" do
    test "acquires lock on unlocked sandbox", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire(sandbox_path, "agent-1")
    end

    test "returns {:error, :timeout} when lock is held by another agent (retries exhausted)",
         %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire(sandbox_path, "agent-1")
      assert {:error, :timeout} = Lock.acquire(sandbox_path, "agent-2", max_retries: 2, base_delay_ms: 1, multiplier: 1.0)
    end

    test "returns {:error, :locked} when max_retries is 0 and lock is held",
         %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire(sandbox_path, "agent-1")
      assert {:error, :locked} = Lock.acquire(sandbox_path, "agent-2", max_retries: 0)
    end

    test "reclaims stale lock when TTL exceeded", %{sandbox_path: sandbox_path} do
      lock_dir = Path.join(sandbox_path, ".lock")
      File.mkdir_p!(lock_dir)

      stale_data = %{
        agent_id: "agent-1",
        created_at: System.os_time(:second) - 120,
        ttl_seconds: 60
      }

      File.write!(Path.join(lock_dir, "agent-1.lock"), Jason.encode!(stale_data))

      assert :ok = Lock.acquire(sandbox_path, "agent-2")

      lock_file = Path.join([sandbox_path, ".lock", "agent-2.lock"])
      assert File.exists?(lock_file)
    end

    test "reclaims lock with corrupt lock file", %{sandbox_path: sandbox_path} do
      lock_dir = Path.join(sandbox_path, ".lock")
      File.mkdir_p!(lock_dir)
      File.write!(Path.join(lock_dir, "agent-1.lock"), "not-json")

      assert :ok = Lock.acquire(sandbox_path, "agent-2")
    end

    test "returns {:error, :timeout} after exhausting retries", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire(sandbox_path, "agent-1", ttl_seconds: 60)
      assert {:error, :timeout} = Lock.acquire(sandbox_path, "agent-2", max_retries: 3, base_delay_ms: 1, multiplier: 1.0)
    end

    test "acquires lock for integer agent_id", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire(sandbox_path, 42)
      lock_file = Path.join([sandbox_path, ".lock", "42.lock"])
      assert File.exists?(lock_file)
    end

    test "creates .lock directory on first acquire", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire(sandbox_path, "agent-1")
      assert File.dir?(Path.join(sandbox_path, ".lock"))
    end
  end

  describe "acquire!/3" do
    test "returns :ok on successful acquire", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire!(sandbox_path, "agent-1")
    end

    test "raises on failed acquire", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire!(sandbox_path, "agent-1")

      assert_raise RuntimeError, ~r/Lock acquisition failed/, fn ->
        Lock.acquire!(sandbox_path, "agent-2", max_retries: 0)
      end
    end
  end

  describe "release/2" do
    test "releases acquired lock", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire(sandbox_path, "agent-1")
      assert :ok = Lock.release(sandbox_path, "agent-1")
      assert :ok = Lock.acquire(sandbox_path, "agent-1")
    end

    test "is idempotent when lock file does not exist", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.release(sandbox_path, "nonexistent-agent")
    end

    test "allows re-acquire after release", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire(sandbox_path, "agent-1")
      assert :ok = Lock.release(sandbox_path, "agent-1")
      assert :ok = Lock.acquire(sandbox_path, "agent-1")
    end
  end

  describe "contention with exponential backoff" do
    test "second agent acquires after backoff when first releases", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire(sandbox_path, "agent-1")

      task =
        Task.async(fn ->
          Lock.acquire(sandbox_path, "agent-2",
            base_delay_ms: 10,
            multiplier: 1.5,
            max_retries: 10
          )
        end)

      :timer.sleep(30)
      Lock.release(sandbox_path, "agent-1")

      assert Task.await(task, 2000) == :ok
    end

    test "serialized acquires work correctly", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire(sandbox_path, "agent-1")
      assert {:error, :timeout} =
               Lock.acquire(sandbox_path, "agent-2",
                 base_delay_ms: 1,
                 multiplier: 1.0,
                 max_retries: 3
               )

      Lock.release(sandbox_path, "agent-1")

      assert :ok = Lock.acquire(sandbox_path, "agent-2")
    end

    test "custom opts override defaults", %{sandbox_path: sandbox_path} do
      assert :ok = Lock.acquire(sandbox_path, "agent-1", ttl_seconds: 30)
      lock_file = Path.join([sandbox_path, ".lock", "agent-1.lock"])
      {:ok, content} = File.read(lock_file)
      {:ok, data} = Jason.decode(content)
      assert data["ttl_seconds"] == 30
    end
  end
end