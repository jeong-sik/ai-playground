(*
 * OCaml 5 Algebraic Effects PoC — Simplified
 * 
 * Uses Effect.Deep.try_with instead of match_with.
 * Demonstrates: retry via effect handlers (resume from failure point)
 *)
open Printf

(* === Effect declarations === *)
type _ Effect.t +=
  | Retry : unit Effect.t
  | Fail : string -> unit Effect.t
  | Log : string -> unit Effect.t

let () = Effect.perform (Log "start")

(* === Simple try_with approach === *)
let with_retry ~max f =
  let attempts = ref 0 in
  let rec run () =
    incr attempts;
    let attempt = !attempts in
    try f ()
    with Effect.Unhandled (Retry) ->
      if attempt < max then begin
        printf "🔄 Retry %d/%d\n%!" attempt max;
        run ()
      end else
        raise (Failure "max retries")
    | Effect.Unhandled (Fail msg) ->
      printf "💥 Fail: %s\n%!" msg;
      raise (Failure msg)
    | Effect.Unhandled (Log msg) ->
      printf "📝 %s\n%!" msg
  in
  run ()

(* === Deep handler with continuation === *)
let with_deep_retry ~max f =
  let attempts = ref 0 in
  let rec handler : type a r. (a, r) Effect.Deep.handler =
    { Effect.Deep.retc = Fun.id;
      exnc = raise;
      effc = fun (type b) (eff : b Effect.t) ->
        match eff with
        | Retry ->
          Some (Effect.Deep.fiber (fun (k : (b, _) continuation) ->
            incr attempts;
            if !attempts < max then begin
              printf "🔄 Deep retry %d/%d, resuming...\n%!" !attempts max;
              Effect.Deep.continue k ()
            end else begin
              printf "❌ Max retries (%d)\n%!" max;
              Effect.Deep.discontinue k (Failure "max retries")
            end))
        | Fail msg ->
          Some (Effect.Deep.fiber (fun (k : (b, _) continuation) ->
            printf "💥 Deep fail: %s\n%!" msg;
            Effect.Deep.discontinue k (Failure msg)))
        | Log msg ->
          Some (Effect.Deep.fiber (fun (k : (b, _) continuation) ->
            printf "📝 %s\n%!" msg;
            Effect.Deep.continue k ()))
        | _ -> None
    }
  in
  incr attempts;
  Effect.Deep.try_with f () handler

(* === Simulated operations === *)
let unstable_task ~fail_rate id =
  let roll = Random.float 1.0 in
  if roll < fail_rate then begin
    printf "💥 %s failed (roll=%.2f)\n%!" id roll;
    Effect.perform Retry
  end else
    printf "✅ %s succeeded\n%!" id

(* === Main === *)
let () =
  Random.self_init ();
  printf "=== OCaml 5 Algebraic Effects — Keeper Retry PoC ===\n\n%!";

  (* Part 1: Simple effect retry *)
  printf "--- Part 1: Simple Retry (max 5, 60%% fail) ---\n%!";
  begin try
    with_retry ~max:5 (fun () ->
      unstable_task ~fail_rate:0.6 "task-001"
    )
  with Failure msg ->
    printf "Result: %s\n%!" msg
  end;

  printf "\n--- Part 2: Deep Handler Retry (max 5, 60%% fail) ---\n%!";
  begin try
    with_deep_retry ~max:5 (fun () ->
      unstable_task ~fail_rate:0.6 "task-002"
    )
  with Failure msg ->
    printf "Result: %s\n%!" msg
  end;

  printf "\n=== Summary ===\n%!";
  printf "Simple: Effect.perform + Effect.Unhandled (no continuation)\n%!";
  printf "Deep: Effect.Deep.try_with + continuation (can resume!)\n%!";
  printf "\n🔑 Deep handlers are more powerful — they keep the continuation.\n%!"