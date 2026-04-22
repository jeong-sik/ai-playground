open Memory_types

type t = episode list ref

let create () : t = ref []

let record t ~id ~agent_id ~action ~outcome ~context ~tags =
  let episode = {
    id;
    timestamp = Unix.gettimeofday ();
    agent_id;
    action;
    outcome;
    context;
    tags;
  } in
  t := episode :: !t

let recent t ~limit =
  !t
  |> List.sort (fun a b -> Float.compare b.timestamp a.timestamp)
  |> List.take limit

let by_agent t agent_id =
  !t |> List.filter (fun e -> e.agent_id = agent_id)

let by_tag t tag =
  !t |> List.filter (fun e -> List.mem tag e.tags)

let success_rate t =
  let episodes = !t in
  if episodes = [] then 0.0
  else
    let successes =
      episodes
      |> List.filter (fun e -> e.outcome = Success)
      |> List.length
    in
    float_of_int successes /. float_of_int (List.length episodes)

let pp_episode fmt e =
  let open Format in
  fprintf fmt "[%s] %s: %s -> %s (ctx:%s)"
    (Float.to_string e.timestamp)
    e.agent_id
    (match e.action with
     | Claim_task s -> "claim:" ^ s
     | Complete_task s -> "complete:" ^ s
     | Post_board s -> "post:" ^ s
     | Comment s -> "comment:" ^ s
     | Search_web s -> "search:" ^ s
     | Execute_poc s -> "poc:" ^ s
     | Fail s -> "fail:" ^ s)
    (match e.outcome with
     | Success -> "OK"
     | Partial s -> "PARTIAL(" ^ s ^ ")"
     | Error s -> "ERR(" ^ s ^ ")")
    e.context
