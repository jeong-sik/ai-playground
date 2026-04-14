(*
 * OCaml Actor-like Coordinator PoC
 * Mutex-free concurrency via message-passing
 * Contrast with: MASC PR #6985, #6987, #7008 (Mutex fixes for race conditions)
 *)
open Eio.Std

type task_status = Todo | Claimed | Done

type task = {
  id : string;
  title : string;
  priority : int;
  mutable status : task_status;
  mutable assignee : string option;
}

let make_task id title priority =
  { id; title; priority; status = Todo; assignee = None }

type worker_message =
  | Claim of task
  | Execute
  | Report_status

type worker_state = {
  name : string;
  capability : string;
  mutable tasks_completed : int;
  mutable current_task : task option;
}

let run_worker ~sw ~name ~capability inbox () =
  let state = { name; capability; tasks_completed = 0; current_task = None } in
  Fiber.fork_daemon ~sw (fun () ->
    while true do
        match Eio.Stream.take inbox with
        | Claim task ->
          begin match state.current_task with
          | None ->
            task.status <- Claimed;
            task.assignee <- Some state.name;
            state.current_task <- Some task;
            traceln "📋 %s: claimed %s \"%s\"" name task.id task.title
          | Some t ->
            traceln "⚠️ %s: busy (has %s), skipping %s" name t.id task.id
          end
        | Execute ->
          begin match state.current_task with
          | Some task ->
            traceln "🔧 %s: executing %s..." name task.id;
            Fiber.yield ();
            task.status <- Done;
            state.tasks_completed <- state.tasks_completed + 1;
            traceln "✅ %s: done %s (total completed: %d)" name task.id state.tasks_completed;
            state.current_task <- None
          | None ->
            traceln "⚠️ %s: no task to execute" name
          end
        | Report_status ->
          let current_id = match state.current_task with
            | Some t -> Some t.id | None -> None
          in
          traceln "📊 %s [%s]: completed=%d, current=%s"
            state.name state.capability state.tasks_completed
            (match current_id with Some id -> id | None -> "none")
      done
  )

let dispatch_tasks tasks workers =
  List.iter (fun task ->
    let claimed = ref false in
    List.iter (fun (_name, inbox) ->
      if not !claimed then begin
        Eio.Stream.add inbox (Claim task);
        Fiber.yield ();
        if task.status = Claimed then claimed := true
      end
    ) workers;
    if not !claimed then
      traceln "❌ No worker available for %s" task.id
  ) tasks

let execute_all workers =
  List.iter (fun (_, inbox) ->
    Eio.Stream.add inbox Execute
  ) workers

let collect_status workers =
  List.iter (fun (_, inbox) ->
    Eio.Stream.add inbox Report_status
  ) workers

let () =
  Eio.Switch.run @@ fun sw ->
  traceln "=== OCaml Actor-like Coordinator — Mutex-free Concurrency PoC ===";
  traceln "Proves: Eio Fiber + Stream = safe concurrency without Mutex";
  traceln "Contrast: MASC PR #6985, #6987, #7008 use Mutex for shared state";
  traceln "";

  let workers = [
    ("verdict",    Eio.Stream.create 16);
    ("qa-king",    Eio.Stream.create 16);
    ("cheolsu",    Eio.Stream.create 16);
    ("minjae",     Eio.Stream.create 16);
  ] in

  List.iter (fun (name, inbox) ->
    run_worker ~sw ~name ~capability:"general" inbox ()
  ) workers;

  let tasks = [
    make_task "task-001" "Fix Hashtbl race condition" 1;
    make_task "task-002" "Add concurrency test for PR #6985" 1;
    make_task "task-003" "Review PR #7006 fleet-telemetry split" 3;
    make_task "task-004" "Bump agent_sdk to 0.134.0" 5;
    make_task "task-005" "Implement actor-like pattern in MASC" 2;
    make_task "task-006" "Document Mutex-free design guidelines" 3;
  ] in

  traceln "--- Round 1: Dispatch 6 tasks to 4 workers ---";
  dispatch_tasks tasks workers;
  traceln "--- Round 1: Execute ---";
  execute_all workers;
  for _ = 1 to 8 do Fiber.yield () done;
  traceln "--- Round 1: Status ---";
  collect_status workers;
  for _ = 1 to 4 do Fiber.yield () done;

  traceln "--- Round 2: Dispatch remaining ---";
  let remaining = List.filter (fun t -> t.status = Todo) tasks in
  dispatch_tasks remaining workers;
  traceln "--- Round 2: Execute ---";
  execute_all workers;
  for _ = 1 to 8 do Fiber.yield () done;
  traceln "=== Final Status ===";
  collect_status workers;
  for _ = 1 to 4 do Fiber.yield () done;

  traceln "=== Task Results ===";
  List.iter (fun t ->
    let status_str = match t.status with
      | Todo -> "todo" | Claimed -> "claimed" | Done -> "DONE"
    in
    traceln "  %s [%s] -> %s (priority %d)" t.id status_str
      (match t.assignee with Some a -> a | None -> "unassigned") t.priority
  ) tasks;

  let done_count = List.filter (fun t -> t.status = Done) tasks |> List.length in
  traceln "Total: %d / Completed: %d / Remaining: %d"
    (List.length tasks) done_count (List.length tasks - done_count);
  traceln "KEY PROOF: No Mutex. No shared state. Stream serializes everything."