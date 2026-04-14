(*
 * OCaml Supervisor Pattern PoC
 * 
 * Erlang/OTP Supervisor in pure OCaml.
 * When a child "process" crashes, the supervisor automatically restarts it.
 * 
 * Key insight: Supervision trees = fault tolerance by design.
 * MASC keepers could benefit from this pattern — auto-restart on crash.
 *)
open Printf

[@@@warning "-32-37"]

(* === Bounded mailbox === *)
module Mailbox = struct
  type 'a t = {
    items : 'a Queue.t;
    mutable closed : bool;
    lock : Mutex.t;
    not_empty : Condition.t;
    not_full : Condition.t;
    capacity : int;
  }

  let create capacity = {
    items = Queue.create ();
    closed = false;
    lock = Mutex.create ();
    not_empty = Condition.create ();
    not_full = Condition.create ();
    capacity;
  }

  let send t msg =
    Mutex.lock t.lock;
    while Queue.length t.items >= t.capacity do
      Condition.wait t.not_full t.lock
    done;
    Queue.push msg t.items;
    Condition.signal t.not_empty;
    Mutex.unlock t.lock

  let recv t =
    Mutex.lock t.lock;
    while Queue.is_empty t.items && not t.closed do
      Condition.wait t.not_empty t.lock
    done;
    if Queue.is_empty t.items then begin
      Mutex.unlock t.lock;
      None
    end else begin
      let msg = Queue.pop t.items in
      Condition.signal t.not_full;
      Mutex.unlock t.lock;
      Some msg
    end

  let close t =
    Mutex.lock t.lock;
    t.closed <- true;
    Condition.broadcast t.not_empty;
    Mutex.unlock t.lock
end

(* === Child specification === *)
type restart_policy =
  | Permanent   (* Always restart *)
  | Temporary   (* Never restart *)
  | Transient    (* Restart only on abnormal exit *)

type child_spec = {
  id : string;
  init : unit -> unit;
  restart : restart_policy;
  mutable crash_count : int;
  mutable restart_count : int;
}

type child_message =
  | Stop
  | Crash of string
  | Heartbeat

type child_state = {
  spec : child_spec;
  mutable running : bool;
  mutable _thread : Thread.t option;
  mailbox : child_message Mailbox.t;
}
[@@warning "-69"]

type supervisor = {
  name : string;
  children : child_state list;
  mutable total_restarts : int;
  mutable max_restarts : int;
  mutable _restart_window : float;
  mutable _restarts_in_window : int;
  mutable _window_start : float;
}
[@@warning "-69"]

let permanent id init = { id; init; restart = Permanent; crash_count = 0; restart_count = 0 }
let temporary id init = { id; init; restart = Temporary; crash_count = 0; restart_count = 0 }
let transient id init = { id; init; restart = Transient; crash_count = 0; restart_count = 0 }

let start_child child =
  child.running <- true;
  child.spec.restart_count <- 0;
  let mailbox = child.mailbox in
  let th = Thread.create (fun () ->
    try
      child.spec.init ();
      child.running <- false;
      printf "🛑 %s: exited normally\n%!" child.spec.id
    with exn ->
      child.running <- false;
      child.spec.crash_count <- child.spec.crash_count + 1;
      let msg = Printexc.to_string exn in
      printf "💥 %s: CRASHED — %s\n%!" child.spec.id msg;
      (* Signal supervisor *)
      Mailbox.send mailbox (Crash msg)
  ) () in
  child._thread <- Some th

let create_supervisor ?(max_restarts=3) ?(restart_window=60.0) name specs =
  let children = List.map (fun spec ->
    { spec; running = false; _thread = None; mailbox = Mailbox.create 16 }
  ) specs in
  { name; children; total_restarts = 0; max_restarts;
    _restart_window = restart_window; _restarts_in_window = 0;
    _window_start = Unix.time () }

let start_supervisor sup =
  printf "🚀 Starting supervisor \"%s\" with %d children\n%!"
    sup.name (List.length sup.children);
  List.iter start_child sup.children

let restart_child sup child =
  if child.spec.restart = Temporary then
    printf "⚠️ %s: temporary child, not restarting\n%!" child.spec.id
  else begin
    child.spec.restart_count <- child.spec.restart_count + 1;
    sup.total_restarts <- sup.total_restarts + 1;
    printf "🔄 %s: restarting (attempt %d, total restarts: %d)\n%!"
      child.spec.id child.spec.restart_count sup.total_restarts;
    let now = Unix.time () in
    if sup.total_restarts > sup.max_restarts then
      printf "🔴 SUPERVISOR %s: max restarts (%d) exceeded! Giving up.\n%!"
        sup.name sup.max_restarts
    else begin
      Thread.delay 0.1;
      ignore now;
      start_child child
    end
  end

let monitor sup =
  let any_restarted = ref false in
  List.iter (fun child ->
    match Mailbox.recv child.mailbox with
    | Some (Crash _msg) ->
      restart_child sup child;
      any_restarted := true
    | Some Stop ->
      printf "🛑 %s: stopped\n%!" child.spec.id
    | Some Heartbeat ->
      () (* ignore *)
    | None ->
      ()
  ) sup.children;
  !any_restarted

(* === Demo workers === *)
let task_worker () =
  printf "📋 task_worker: starting...\n%!";
  for i = 1 to 3 do
    Thread.delay 0.1;
    printf "📋 task_worker: processing task %d\n%!" i
  done;
  (* Simulate crash *)
  if Random.float 1.0 < 0.5 then
    raise (Failure "task_worker: simulated crash!")

let db_worker () =
  printf "🗄️ db_worker: starting...\n%!";
  for i = 1 to 5 do
    Thread.delay 0.1;
    printf "🗄️ db_worker: query %d\n%!" i
  done

let cache_child () =
  printf "💾 cache_worker: starting...\n%!";
  Thread.delay 0.2;
  printf "💾 cache_worker: cache warmed up\n%!";
  if Random.float 1.0 < 0.6 then
    raise (Failure "cache_worker: connection lost!")

let report_child () =
  printf "📊 report_worker: starting...\n%!";
  Thread.delay 0.3;
  printf "📊 report_worker: report generated\n%!"

(* === Main === *)
let () =
  Random.self_init ();
  printf "=== OCaml Supervisor Pattern — Erlang/OTP-style Fault Tolerance ===\n\n%!";

  let children_specs = [
    permanent "task_worker" task_worker;
    permanent "db_worker" db_worker;
    transient "cache_child" cache_child;
    temporary "report_child" report_child;
  ] in

  let sup = create_supervisor ~max_restarts:5 "masc-keeper-sup" children_specs in
  start_supervisor sup;

  (* Monitor loop *)
  let rec loop iterations =
    if iterations <= 0 then ()
    else begin
      Thread.delay 0.2;
      let _ = monitor sup in
      loop (iterations - 1)
    end
  in
  loop 20;

  printf "\n=== Final Status ===\n%!";
  List.iter (fun child ->
    printf "  %s [%s]: crashes=%d restarts=%d running=%b\n%!"
      child.spec.id
      (match child.spec.restart with Permanent -> "permanent" | Temporary -> "temp" | Transient -> "transient")
      child.spec.crash_count child.spec.restart_count child.running
  ) sup.children;
  printf "\nTotal supervisor restarts: %d\n%!" sup.total_restarts;
  printf "\n🔑 KEY INSIGHT: Supervisor auto-restarts crashed children.\n%!";
  printf "   Permanent = always restart. Transient = only on crash. Temporary = never.\n%!";
  printf "   MASC keepers could use this pattern for fault-tolerant task execution.\n%!";
  printf "   Combined with Actor Coordinator + Retry/Circuit Breaker = complete fault tolerance.\n%!"