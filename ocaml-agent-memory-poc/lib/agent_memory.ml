open Memory_types

type t = {
  episodic : Episodic_memory.t;
  semantic : Semantic_memory.t;
  procedural : Procedural_memory.t;
}

let create () : t = {
  episodic = Episodic_memory.create ();
  semantic = Semantic_memory.create ();
  procedural = Procedural_memory.create ();
}

(* High-level agent operations *)

let record_experience t ~agent_id ~action ~outcome ~context ~tags =
  let id = Printf.sprintf "ep-%f" (Unix.gettimeofday ()) in
  Episodic_memory.record t.episodic ~id ~agent_id ~action ~outcome ~context ~tags

let learn_concept t concept =
  Semantic_memory.add_concept t.semantic concept

let learn_belief t belief =
  Semantic_memory.add_belief t.semantic belief

let register_skill t skill =
  Procedural_memory.register t.procedural skill

let recall_similar_experiences t ~agent_id ~tag ~limit =
  let by_agent = Episodic_memory.by_agent t.episodic agent_id in
  let combined =
    List.filter (fun e -> List.mem tag e.tags) by_agent
  in
  List.take limit combined

let suggest_skill t trigger =
  Procedural_memory.by_trigger t.procedural trigger

let reflect_on_performance t agent_id =
  let episodes = Episodic_memory.by_agent t.episodic agent_id in
  let total = List.length episodes in
  let successes =
    episodes |> List.filter (fun e -> e.outcome = Success) |> List.length
  in
  let failures =
    episodes |> List.filter (fun e -> match e.outcome with Error _ -> true | _ -> false) |> List.length
  in
  let rate = if total = 0 then 0.0 else float_of_int successes /. float_of_int total in
  (total, successes, failures, rate)

let pp_summary fmt t agent_id =
  let open Format in
  let total, succ, fail, rate = reflect_on_performance t agent_id in
  fprintf fmt "=== Agent Memory Summary for %s ===@." agent_id;
  fprintf fmt "Episodes: %d total, %d success, %d fail (rate: %.2f%%)@."
    total succ fail (rate *. 100.0);
  
  let recent = Episodic_memory.recent t.episodic ~limit:5 in
  fprintf fmt "@.Recent episodes:@.";
  List.iter (fun e -> fprintf fmt "  %a@." Episodic_memory.pp_episode e) recent;
  
  let beliefs = Semantic_memory.confidence_above t.semantic 0.7 in
  fprintf fmt "@.High-confidence beliefs (>0.7):@.";
  List.iter (fun b -> fprintf fmt "  %a@." Semantic_memory.pp_belief b) beliefs;
  
  let skills = Procedural_memory.all_skills t.procedural in
  fprintf fmt "@.Registered skills: %d@." (List.length skills);
  List.iter (fun s -> fprintf fmt "  - %s (%.2f%%)@." s.name (s.success_rate *. 100.0)) skills
