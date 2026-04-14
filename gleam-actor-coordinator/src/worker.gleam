//// Worker actor — models a MASC keeper that claims and executes tasks
//// Uses Gleam OTP actor pattern for fault-tolerant task processing

import gleam/erlang/process.{type Subject}
import gleam/otp/actor
import gleam/io
import gleam/int
import task_.{type Task}

pub type WorkerState {
  WorkerState(
    name: String,
    capability: String,
    tasks_completed: Int,
    current_task: Option(Task),
  )
}

pub type WorkerMessage {
  /// Coordinator sends a task to claim
  ClaimTask(task: Task)
  /// Report current status back to coordinator
  StatusReport
  /// Simulate task execution completion
  CompleteTask(result: String)
  /// Crash simulation for fault tolerance testing
  Crash
}

/// Initialize a new worker
pub fn new(name: String, capability: String) -> WorkerState {
  WorkerState(
    name: name,
    capability: capability,
    tasks_completed: 0,
    current_task: None,
  )
}

/// Handle incoming messages
fn handle_message(
  msg: WorkerMessage,
  state: WorkerState,
) -> actor.Next(WorkerMessage, WorkerState) {
  case msg {
    ClaimTask(task) -> {
      case state.current_task {
        None -> {
          let new_state = WorkerState(
            ..state,
            current_task: Some(task_.claim(task, state.name)),
          )
          actor.continue(new_state)
        }
        Some(_) -> {
          // Worker is busy, cannot claim another task
          actor.continue(state)
        }
      }
    }

    StatusReport -> {
      let status = case state.current_task {
        None -> "idle"
        Some(t) -> "working on " <> t.id <> ": " <> t.title
      }
      io.println(
        state.name
        <> " ["
        <> state.capability
        <> "] — "
        <> status
        <> " — completed: "
        <> int.to_string(state.tasks_completed),
      )
      actor.continue(state)
    }

    CompleteTask(result) -> {
      case state.current_task {
        Some(task) -> {
          let done_task = task_.done(task, result)
          io.println(
            state.name
              <> " completed "
              <> done_task.id
              <> ": "
              <> result,
          )
          let new_state = WorkerState(
            ..state,
            tasks_completed: state.tasks_completed + 1,
            current_task: None,
          )
          actor.continue(new_state)
        }
        None -> actor.continue(state)
      }
    }

    Crash -> {
      // Simulate a crash — actor stops, supervisor restarts
      panic as "Simulated worker crash: " <> state.name
    }
  }
}

/// Start a worker actor
pub fn start(
  name: String,
  capability: String,
) -> Result(actor.Subject(WorkerMessage), actor.StartError) {
  let state = new(name, capability)
  actor.new(state)
  |> actor.on_message(handle_message)
  |> actor.start
}
