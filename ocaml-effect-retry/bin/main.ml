(*
 * OCaml Retry & Circuit Breaker PoC
 * 
 * Demonstrates fault-tolerant patterns for MASC keeper operations.
 * Pure OCaml — no external dependencies (just unix for timestamps).
 *
 * Key insight: Separating "what to do" from "what happens on failure"
 * enables patterns like retry, circuit breaker, supervision trees.
 *)
type _ Effect.t +=
  | Retry : unit Effect.t
  | Fail : string -> _ Effect.t
  | Circuit_open : bool Effect.t
  | Sleep : float -> unit Effect.t
[@@warning "-38"]

(* === Circuit breaker state === *)
type circuit_state = {
  mutable failure_count : int;
  mutable is_open : bool;
  threshold : int;
  mutable _last_failure : float;
  _cooldown : float;
}
[@@warning "-69"]

let create_circuit ~threshold ~cooldown = {
  failure_count = 0; is_open = false; threshold;
  _last_failure = 0.0; _cooldown = cooldown
}

(* === Retry handler — retries N times before giving up === *)
let with_retry ~max_attempts f =
  let attempts = ref 0 in
  let rec loop () =
    attempts := !attempts + 1;
    try f ()
    with Failure msg ->
      if !attempts < max_attempts then begin
        Printf.printf "🔄 Retry: attempt %d/%d (%s), retrying...\n%!" !attempts max_attempts msg;
        loop ()
      end else begin
        Printf.printf "❌ Retry: max attempts (%d) exceeded\n%!" max_attempts;
        raise (Failure "max retries exceeded")
      end
  in
  loop ()

(* === Circuit breaker handler === *)
let with_circuit_breaker circuit f =
  if circuit.is_open then begin
    Printf.printf "🔴 Circuit OPEN — rejecting call (failures: %d)\n%!" circuit.failure_count;
    Error "circuit open"
  end else
    try
      let result = f () in
      circuit.failure_count <- 0;
      Ok result
    with Failure msg ->
      circuit.failure_count <- circuit.failure_count + 1;
      circuit._last_failure <- Unix.time ();
      Printf.printf "⚠️ Circuit: failure %d/%d — %s\n%!" 
        circuit.failure_count circuit.threshold msg;
      if circuit.failure_count >= circuit.threshold then begin
        circuit.is_open <- true;
        Printf.printf "🔴 Circuit TRIPPED — now open\n%!"
      end;
      Error msg

(* === Simulated keeper operations === *)
let unstable_task ~fail_rate task_id =
  let roll = Random.float 1.0 in
  if roll < fail_rate then begin
    Printf.printf "💥 task %s FAILED (roll=%.2f)\n%!" task_id roll;
    raise (Failure (Printf.sprintf "task %s failed" task_id))
  end else begin
    Printf.printf "✅ task %s SUCCEEDED\n%!" task_id;
    ()
  end

let external_api_call ~fail_rate =
  let roll = Random.float 1.0 in
  if roll < fail_rate then begin
    Printf.printf "💥 API call FAILED\n%!";
    raise (Failure "API call failed")
  end else begin
    Printf.printf "✅ API call SUCCEEDED\n%!";
    "result"
  end

(* === Main demo === *)
let () =
  Random.self_init ();
  Printf.printf "=== OCaml Retry & Circuit Breaker — Fault-Tolerant Keeper PoC ===\n\n%!";

  (* Part 1: Retry pattern *)
  Printf.printf "--- Part 1: Retry Pattern (max 5 attempts, 70%% fail rate) ---\n%!";
  begin try
    let _ = with_retry ~max_attempts:5 (fun () ->
      unstable_task ~fail_rate:0.7 "task-001"
    ) in
    Printf.printf "Result: success\n\n%!"
  with Failure e ->
    Printf.printf "Result: failed — %s\n\n%!" e
  end;

  (* Part 2: Circuit breaker *)
  Printf.printf "--- Part 2: Circuit Breaker (threshold 3, 80%% fail rate) ---\n%!";
  let circuit = create_circuit ~threshold:3 ~cooldown:60.0 in
  for _i = 1 to 5 do
    let result = with_circuit_breaker circuit (fun () ->
      external_api_call ~fail_rate:0.8
    ) in
    Printf.printf "  -> %s\n%!" (match result with Ok _ -> "OK" | Error e -> Printf.sprintf "Error: %s" e)
  done;
  Printf.printf "\nCircuit state: %s (failures: %d)\n\n%!"
    (if circuit.is_open then "OPEN" else "CLOSED")
    circuit.failure_count;

  (* Part 3: Combined *)
  Printf.printf "--- Part 3: Combined (retry 3x inside circuit breaker, threshold 2) ---\n%!";
  let circuit2 = create_circuit ~threshold:2 ~cooldown:60.0 in
  for _i = 1 to 4 do
    let result = with_circuit_breaker circuit2 (fun () ->
      with_retry ~max_attempts:3 (fun () ->
        unstable_task ~fail_rate:0.6 (Printf.sprintf "combined-%d" _i)
      )
    ) in
    Printf.printf "  -> %s\n%!" (match result with Ok () -> "OK" | Error e -> Printf.sprintf "Error: %s" e)
  done;

  Printf.printf "\n=== Summary ===\n%!";
  Printf.printf "1. Retry: Automatic retry without manual loop\n%!";
  Printf.printf "2. Circuit Breaker: Stop calling failing services\n%!";
  Printf.printf "3. Combined: Retry within circuit breaker = resilient keeper\n%!";
  Printf.printf "\n🔑 Next step: OCaml 5 Effect Handlers would make this even cleaner\n%!";
  Printf.printf "   Effect.Deep.try_with gives you the continuation,\n%!";
  Printf.printf "   enabling resume-from-failure-point semantics\n%!"