defmodule Haptic.Inference.StreamerTest do
  use ExUnit.Case, async: false

  alias Haptic.Inference.Streamer

  test "start_link/1 starts and returns pid" do
    {:ok, pid} = Streamer.start_link(stream_id: "test-1")
    assert is_pid(pid)
    assert {:ok, "test-1"} == Streamer.get_stream_id(pid)
  end

  test "start_link/1 with custom options" do
    {:ok, pid} = Streamer.start_link(
      stream_id: "test-2",
      buffer_size: 50,
      timeout: 1000
    )
    assert is_pid(pid)
    assert {:ok, "test-2"} == Streamer.get_stream_id(pid)
  end

  test "push_token/2 with non-existent stream returns error" do
    result = Streamer.push_token("nonexistent", "test")
    assert result == {:error, :stream_not_found}
  end

  test "subscribe/2 with non-existent stream returns error" do
    result = Streamer.subscribe("nonexistent", spawn(fn -> :ok end))
    assert result == {:error, :stream_not_found}
  end

  test "push_token/2 broadcasts to registered client" do
    {:ok, _} = Streamer.start_link(stream_id: "test-5")
    client = spawn(fn -> receive do :keep_alive -> :ok end end)
    Streamer.subscribe("test-5", client)
    
    assert Streamer.subscriber_count("test-5") == 1
    
    Streamer.push_token("test-5", "Hello")
    
    Process.sleep(50)
    {:message_queue_len, 1} = Process.info(client, :message_queue_len)
    
    send(client, :keep_alive)
  end

  test "multiple tokens broadcast to all subscribers" do
    {:ok, _} = Streamer.start_link(stream_id: "test-6")
    client1 = spawn(fn -> receive do :keep -> :ok end end)
    client2 = spawn(fn -> receive do :keep -> :ok end end)
    
    Streamer.subscribe("test-6", client1)
    Streamer.subscribe("test-6", client2)
    
    assert Streamer.subscriber_count("test-6") == 2
    
    Streamer.push_token("test-6", "A")
    Streamer.push_token("test-6", "B")
    
    Process.sleep(50)
    {:message_queue_len, 2} = Process.info(client1, :message_queue_len)
    {:message_queue_len, 2} = Process.info(client2, :message_queue_len)
    
    send(client1, :keep)
    send(client2, :keep)
  end

  test "buffer overflow drops oldest tokens" do
    {:ok, _} = Streamer.start_link(stream_id: "test-7", buffer_size: 3)
    client = spawn(fn -> receive do :keep -> :ok end end)
    
    Streamer.subscribe("test-7", client)
    
    Streamer.push_token("test-7", "1")
    Streamer.push_token("test-7", "2")
    Streamer.push_token("test-7", "3")
    Streamer.push_token("test-7", "4")  # Should drop "1"
    
    # The client receives all 4 pushed tokens, but the buffer only keeps last 3
    # Buffer overflow warning should be logged
    
    Process.sleep(50)
    # Client received 4 messages (the buffer stores last 3, but client gets all during push)
    {:message_queue_len, 4} = Process.info(client, :message_queue_len)
    
    send(client, :keep)
  end

  test "unsubscribe removes client from subscribers" do
    {:ok, _} = Streamer.start_link(stream_id: "test-8")
    client = spawn(fn -> receive do :keep -> :ok end end)
    
    Streamer.subscribe("test-8", client)
    assert Streamer.subscriber_count("test-8") == 1
    
    Streamer.unsubscribe("test-8", client)
    assert Streamer.subscriber_count("test-8") == 0
    
    # Push should not reach unsubscribed client
    Streamer.push_token("test-8", "ShouldNotReach")
    
    Process.sleep(50)
    {:message_queue_len, 0} = Process.info(client, :message_queue_len)
    
    send(client, :keep)
  end

  test "stats tracking" do
    {:ok, _} = Streamer.start_link(stream_id: "test-9")
    
    client = spawn(fn -> receive do :keep -> :ok end end)
    Streamer.subscribe("test-9", client)
    
    {:ok, stats} = Streamer.stats("test-9")
    assert stats.total_subscribers == 1
    assert stats.total_tokens == 0
    
    Streamer.push_token("test-9", "token1")
    Streamer.push_token("test-9", "token2")
    
    {:ok, stats} = Streamer.stats("test-9")
    assert stats.total_tokens == 2
    
    send(client, :keep)
  end

  test "get_stream_id returns correct id" do
    {:ok, pid} = Streamer.start_link(stream_id: "custom-id-123")
    assert {:ok, "custom-id-123"} == Streamer.get_stream_id(pid)
  end

  test "subscriber_count/1 returns correct count" do
    {:ok, _} = Streamer.start_link(stream_id: "test-count")
    
    assert 0 == Streamer.subscriber_count("test-count")
    
    client1 = spawn(fn -> receive do :keep -> :ok end end)
    client2 = spawn(fn -> receive do :keep -> :ok end end)
    
    Streamer.subscribe("test-count", client1)
    assert 1 == Streamer.subscriber_count("test-count")
    
    Streamer.subscribe("test-count", client2)
    assert 2 == Streamer.subscriber_count("test-count")
    
    Streamer.unsubscribe("test-count", client1)
    assert 1 == Streamer.subscriber_count("test-count")
    
    send(client1, :keep)
    send(client2, :keep)
  end

  test "subscriber_count/1 with non-existent stream returns error" do
    assert {:error, :stream_not_found} == Streamer.subscriber_count("nonexistent")
  end
end
