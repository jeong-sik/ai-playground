//// Coordinator — assigns tasks to workers using actor message passing
//// No Mutex needed: actor mailbox serializes all access naturally

import gleam/erlang/process.{type Subject}
import gleam/list
import gleam/otp/actor
import gleam/io
import gleam/int
import task_.{type Task, is_available}
import worker.{type WorkerMessage}

pub type CoordinatorState {
  CoordinatorState(
    backlog: List(Task),
    workers: List(#(String, Subject(WorkerMessage))),
    completed: Int,
  )
}

pub type CoordinatorMessage {
  /// Register a new worker
  RegisterWorker(name: String, subject: Subject(WorkerMessage))
  /// Add tasks to the backlog
  AddTasks(tasks: List(Task))
  /// Assign available tasks to idle workers
  Dispatch
  /// Check overall status
  Overview
  /// Worker reports completion
  WorkerDone(worker_name: String, task_id: String, result: String)
}

fn handle_message(
  msg: CoordinatorMessage,
  state: CoordinatorState,
) -> actor.Next(CoordinatorMessage, CoordinatorState) {
  case msg {
    RegisterWorker(name, subject) -> {
      let new_workers = [#(name, subject), ..state.workers]
      io.println("📋 Coordinator: registered worker " <> name)
      actor.continue(CoordinatorState(..state, workers: new_workers))
    }

    AddTasks(tasks) -> {
      let new_backlog = list.append(state.backlog, tasks)
      io.println(
        "📋 Coordinator: added "
          <> int.to_string(list.length(tasks))
          <> " tasks to backlog (total: "
          <> int.to_string(list.length(new_backlog))
          <> ")",
      )
      actor.continue(CoordinatorState(..state, backlog: new_backlog))
    }

    Dispatch -> {
      // Find available tasks and assign to workers
      let available = list.filter(state.backlog, is_available)
      let #(assigned, remaining) = assign_tasks(available, state.workers, [])
      actor.continue(CoordinatorState(
        ..state,
        backlog: list.append(remaining, list.filter(state.backlog, fn(t) { !is_available(t) })),
        completed: state.completed + list.length(assigned),
      ))
    }

    Overview -> {
      io.println("=== Coordinator Overview ===")
      io.println("Workers: " <> int.to_string(list.length(state.workers)))
      io.println("Backlog: " <> int.to_string(list.length(state.backlog)))
      io.println("Completed: " <> int.to_string(state.completed))
      list.each(state.workers, fn(pair) {
        let #(_name, subject) = pair
        process.send(subject, worker.StatusReport)
      })
      actor.continue(state)
    }

    WorkerDone(worker_name, task_id, result) -> {
      io.println(
        "📋 Coordinator: "
          <> worker_name
          <> " completed "
          <> task_id
          <> " — "
          <> result,
      )
      actor.continue(CoordinatorState(
        ..state,
        completed: state.completed + 1,
      ))
    }
  }
}

/// Assign available tasks to workers
fn assign_tasks(
  tasks: List(Task),
  workers: List(#(String, Subject(WorkerMessage))),
  assigned: List(Task),
) -> #(List(Task), List(Task)) {
  case tasks, workers {
    [], _, _ -> #(assigned, [])
    _, [], _ -> #(assigned, tasks)
    [task, ..rest_tasks], [#(_name, subject), ..rest_workers], acc -> {
      // Send task to worker
      process.send(subject, worker.ClaimTask(task))
      assign_tasks(rest_tasks, rest_workers, [task, ..acc])
    }
  }
}

/// Start the coordinator actor
pub fn start() -> Result(actor.Subject(CoordinatorMessage), actor.StartError) {
  let state = CoordinatorState(backlog: [], workers: [], completed: 0)
  actor.new(state)
  |> actor.on_message(handle_message)
  |> actor.start
}
