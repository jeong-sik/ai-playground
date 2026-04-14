//// Task type definition — models MASC task lifecycle
//// todo → claimed → done | cancelled

pub type TaskStatus {
  Todo
  Claimed(by: String)
  Done(result: String)
  Cancelled(reason: String)
}

pub type Task {
  Task(
    id: String,
    title: String,
    priority: Int,
    status: TaskStatus,
  )
}

/// Create a new task with Todo status
pub fn new(id: String, title: String, priority: Int) -> Task {
  Task(id: id, title: title, priority: priority, status: Todo)
}

/// Claim a task for a worker
pub fn claim(task: Task, worker_name: String) -> Task {
  Task(..task, status: Claimed(by: worker_name))
}

/// Mark a task as done
pub fn done(task: Task, result: String) -> Task {
  Task(..task, status: Done(result: result))
}

/// Cancel a task
pub fn cancel(task: Task, reason: String) -> Task {
  Task(..task, status: Cancelled(reason: reason))
}

/// Check if a task is available to claim
pub fn is_available(task: Task) -> Bool {
  case task.status {
    Todo -> True
    _ -> False
  }
}

/// Human-readable status
pub fn status_to_string(status: TaskStatus) -> String {
  case status {
    Todo -> "todo"
    Claimed(by) -> "claimed by " <> by
    Done(result) -> "done: " <> result
    Cancelled(reason) -> "cancelled: " <> reason
  }
}
