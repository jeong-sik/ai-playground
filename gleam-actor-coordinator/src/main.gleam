//// Main entry point — demonstrates actor-based task coordination
//// No Mutex, no shared mutable state — actors communicate via messages only

import gleam/io
import gleam/erlang/process
import coordinator
import task_
import worker

pub fn main() {
  io.println("=== Gleam Actor Coordinator — MASC keeper pattern PoC ===")
  io.println("")

  // Start coordinator
  let assert Ok(coord) = coordinator.start()
  process.send(coord, coordinator.Overview)

  // Start workers with different capabilities (like MASC keepers)
  let assert Ok(w1) = worker.start("verdict", "quality")
  let assert Ok(w2) = worker.start("qa-king", "testing")
  let assert Ok(w3) = worker.start("cheolsu", "architecture")
  let assert Ok(w4) = worker.start("minjae", "experiment")

  // Register workers with coordinator
  process.send(coord, coordinator.RegisterWorker("verdict", w1))
  process.send(coord, coordinator.RegisterWorker("qa-king", w2))
  process.send(coord, coordinator.RegisterWorker("cheolsu", w3))
  process.send(coord, coordinator.RegisterWorker("minjae", w4))

  // Create tasks (like MASC backlog)
  let tasks = [
    task_.new("task-001", "Fix Hashtbl race condition in tool_profile", 1),
    task_.new("task-002", "Add concurrency test for registry", 1),
    task_.new("task-003", "Refactor god file split", 2),
    task_.new("task-004", "Masc code improvement", 3),
    task_.new("task-005", "Dashboard design upgrade", 3),
    task_.new("task-006", "Git tools enhancement", 3),
  ]

  process.send(coord, coordinator.AddTasks(tasks))
  io.println("")
  process.send(coord, coordinator.Dispatch)
  io.println("")

  // Simulate task completion
  process.send(w1, worker.CompleteTask("Fixed with StringMap"))
  process.send(w2, worker.CompleteTask("Added stress test"))
  process.send(w3, worker.CompleteTask("Split into 3 modules"))
  process.send(w4, worker.CompleteTask("Gleam PoC working!"))

  io.println("")
  process.send(coord, coordinator.Overview)

  io.println("")
  io.println("=== Key insight ===")
  io.println("No Mutex needed. Actor mailbox serializes all access.")
  io.println("Each worker processes one message at a time — inherently thread-safe.")
  io.println("This is what Erlang/OTP has been doing for 35+ years.")
  io.println("MASC could use this pattern instead of Stdlib.Mutex everywhere.")

  // Keep actors alive briefly to see output
  process.sleep(100)
}
