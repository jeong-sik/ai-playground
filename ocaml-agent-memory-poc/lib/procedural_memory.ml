open Memory_types

type t = (string, skill) Hashtbl.t

let create () : t = Hashtbl.create 32

let register t skill =
  Hashtbl.replace t skill.name skill

let find t name =
  Hashtbl.find_opt t name

let update_success_rate t name rate =
  match Hashtbl.find_opt t name with
  | Some skill ->
      Hashtbl.replace t name { skill with success_rate = rate; last_used = Some (Unix.gettimeofday ()) }
  | None -> ()

let all_skills t =
  Hashtbl.to_seq_values t |> List.of_seq

let by_trigger t trigger_phrase =
  all_skills t
  |> List.filter (fun s ->
      String.lowercase_ascii s.trigger = String.lowercase_ascii trigger_phrase)

let pp_step fmt step =
  let open Format in
  let rec pp indent s =
    match s with
    | Action a -> fprintf fmt "%s- %s@." indent a
    | Branch (cond, then_, else_) ->
        fprintf fmt "%s? %s@." indent cond;
        List.iter (pp (indent ^ "  ")) then_;
        fprintf fmt "%s: else@." indent;
        List.iter (pp (indent ^ "  ")) else_
    | Loop (cond, body) ->
        fprintf fmt "%s* loop: %s@." indent cond;
        List.iter (pp (indent ^ "  ")) body
    | Retry (s, n) ->
        fprintf fmt "%s! retry up to %d times@." indent n;
        pp (indent ^ "  ") s
  in
  pp "" step

let pp_skill fmt skill =
  let open Format in
  fprintf fmt "Skill: %s (trigger: '%s', success: %.2f%%)@."
    skill.name skill.trigger (skill.success_rate *. 100.0);
  List.iter (pp_step fmt) skill.steps
