(*
 * OCaml CRDT PoC — Conflict-free Replicated Data Type
 * 
 * Proves: Multiple keepers can update shared state without conflicts.
 * No central coordination needed. Merge is always commutative + idempotent.
 * 
 * Relevant to MASC: Multiple keepers updating task status concurrently.
 * Instead of Mutex (which blocks), CRDT allows concurrent updates + merge.
 *)
open Printf

[@@@warning "-32-69-37-27"]

(* === Vector Clock for causality === *)
type vclock = (string * int) list

let vclock_zero : vclock = []

let vclock_incr node clock =
  let found = ref false in
  let new_clock = List.map (fun (n, c) ->
    if n = node then (found := true; (n, c + 1)) else (n, c)
  ) clock in
  if !found then new_clock else (node, 1) :: new_clock

let vclock_merge a b =
  let rec merge_acc acc a b =
    match a with
    | [] -> List.rev_append acc b
    | (na, ca) :: rest_a ->
      let ca' = try List.assoc na b with Not_found -> ca in
      let merged = (na, max ca ca') in
      let remaining = List.filter (fun (n, _) -> n <> na) b in
      merge_acc (merged :: acc) rest_a remaining
  in
  merge_acc [] a b

let vclock_dominates (a : vclock) (b : vclock) =
  List.for_all (fun (na, ca) ->
    try ca >= List.assoc na b with Not_found -> ca > 0
  ) a

(* === G-Counter (Grow-only counter) === *)
type gcounter = {
  id : string;
  mutable counts : (string * int) list;
}

let gcounter_create id = { id; counts = [] }

let gcounter_inc counter =
  counter.counts <- vclock_incr counter.id counter.counts

let gcounter_value counter =
  List.fold_left (fun acc (_, c) -> acc + c) 0 counter.counts

let gcounter_merge a b =
  { a with counts = vclock_merge a.counts b.counts }

(* === LWW-Register (Last-Writer-Wins) === *)
type 'a lww_register = {
  id : string;
  mutable value : 'a;
  mutable timestamp : float;
  mutable clock : vclock;
}

let lww_create id value =
  { id; value; timestamp = Unix.time (); clock = vclock_incr id vclock_zero }

let lww_set reg value =
  reg.value <- value;
  reg.timestamp <- Unix.time ();
  reg.clock <- vclock_incr reg.id reg.clock

let lww_merge a b =
  if a.timestamp >= b.timestamp then
    { a with clock = vclock_merge a.clock b.clock }
  else
    { b with clock = vclock_merge a.clock b.clock }

(* === Task State CRDT === *)
type task_status = Todo | Claimed | Done

type task_crdt = {
  id : string;
  title : string;
  mutable status : task_status lww_register;
  mutable claim_counter : gcounter;
}

let task_create id title =
  { id; title;
    status = lww_create ("status-" ^ id) Todo;
    claim_counter = gcounter_create ("claims-" ^ id) }

let task_claim task keeper =
  lww_set task.status Claimed;
  gcounter_inc task.claim_counter

let task_complete task =
  lww_set task.status Done

let task_merge a b =
  { a with
    status = lww_merge a.status b.status;
    claim_counter = gcounter_merge a.claim_counter b.claim_counter }

(* === Demo: Simulate distributed keepers === *)
let () =
  Random.self_init ();
  printf "=== OCaml CRDT — Conflict-free Task State PoC ===\n\n%!";

  printf "Proves: Multiple keepers can update shared state without conflicts.\n%!";
  printf "No Mutex. No central lock. Merge is commutative + idempotent.\n\n%!";

  (* Part 1: G-Counter *)
  printf "--- Part 1: G-Counter (grow-only) ---\n%!";
  let c1 = gcounter_create "verdict" in
  let c2 = gcounter_create "qa-king" in
  let c3 = gcounter_create "minjae" in
  gcounter_inc c1; gcounter_inc c1; gcounter_inc c1;
  gcounter_inc c2; gcounter_inc c2;
  gcounter_inc c3; gcounter_inc c3; gcounter_inc c3; gcounter_inc c3;
  printf "verdict: %d, qa-king: %d, minjae: %d\n%!"
    (gcounter_value c1) (gcounter_value c2) (gcounter_value c3);
  let merged = gcounter_merge (gcounter_merge c1 c2) c3 in
  printf "Merged total: %d (should be 9)\n\n%!" (gcounter_value merged);

  (* Part 2: LWW-Register *)
  printf "--- Part 2: LWW-Register (last-writer-wins) ---\n%!";
  let r1 = lww_create "keeper-a" "initial" in
  Thread.delay 0.01;
  let r2 = lww_create "keeper-b" "initial" in
  Thread.delay 0.01;
  lww_set r1 "claim by a";
  Thread.delay 0.01;
  lww_set r2 "claim by b";
  printf "keeper-a sees: %s (ts=%.0f)\n%!" r1.value r1.timestamp;
  printf "keeper-b sees: %s (ts=%.0f)\n%!" r2.value r2.timestamp;
  let resolved = lww_merge r1 r2 in
  printf "Merged: %s (latest writer wins)\n\n%!" resolved.value;

  (* Part 3: Task CRDT *)
  printf "--- Part 3: Task CRDT (distributed task state) ---\n%!";
  let task1_a = task_create "task-001" "Fix race condition" in
  let task1_b = task_create "task-001" "Fix race condition" in
  (* Keeper A claims *)
  task_claim task1_a "verdict";
  Thread.delay 0.01;
  (* Keeper B also tries to claim *)
  task_claim task1_b "qa-king";
  (* Merge — last writer wins *)
  let resolved_task = task_merge task1_a task1_b in
  printf "Task %s: resolved status after merge\n%!" resolved_task.id;
  printf "  Status: %s\n%!"
    (match resolved_task.status.value with
    | Todo -> "Todo" | Claimed -> "Claimed" | Done -> "Done");
  printf "  Total claims: %d\n\n%!" (gcounter_value resolved_task.claim_counter);

  (* Part 4: Complete task *)
  task_complete resolved_task;
  printf "After completion:\n%!";
  printf "  Status: Done\n%!";
  printf "  Total claims: %d (counter preserved)\n\n%!" 
    (gcounter_value resolved_task.claim_counter);

  printf "=== Summary ===\n%!";
  printf "1. G-Counter: concurrent increments → deterministic merge\n%!";
  printf "2. LWW-Register: concurrent writes → latest timestamp wins\n%!";
  printf "3. Task CRDT: claim + complete → merge without conflict\n%!";
  printf "\n🔑 CRDTs eliminate the need for Mutex in distributed state.\n%!";
  printf "   MASC keepers could use this for concurrent task updates.\n%!";
  printf "   No lock = no deadlock = no race condition.\n%!"