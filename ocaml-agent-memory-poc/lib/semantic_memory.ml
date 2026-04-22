open Memory_types

type t = {
  concepts : (string, concept) Hashtbl.t;
  beliefs : belief list ref;
}

let create () : t = {
  concepts = Hashtbl.create 64;
  beliefs = ref [];
}

let add_concept t (c : Memory_types.concept) =
  Hashtbl.replace t.concepts c.name c

let get_concept t name =
  Hashtbl.find_opt t.concepts name

let add_belief t belief =
  t.beliefs := belief :: !(t.beliefs)

let beliefs_about t subject =
  !(t.beliefs) |> List.filter (fun b -> b.subject = subject)

let beliefs_with_relation t relation =
  !(t.beliefs) |> List.filter (fun b -> b.relation = relation)

let confidence_above t threshold =
  !(t.beliefs) |> List.filter (fun b -> b.confidence >= threshold)

let infer_related t name =
  let direct =
    !(t.beliefs)
    |> List.filter (fun b -> b.subject = name || b.object_ = name)
    |> List.map (fun b -> if b.subject = name then b.object_ else b.subject)
  in
  let concepts =
    Hashtbl.to_seq_keys t.concepts
    |> List.of_seq
    |> List.filter (fun c ->
        String.length c > 3 &&
        (String.sub name 0 (min 3 (String.length name))) =
        (String.sub c 0 (min 3 (String.length c))))
  in
  List.sort_uniq String.compare (direct @ concepts)

let pp_belief fmt b =
  let open Format in
  let rel_str = match b.relation with
    | Is_a -> "is_a"
    | Part_of -> "part_of"
    | Depends_on -> "depends_on"
    | Contradicts -> "contradicts"
    | Supports -> "supports"
    | Related_to -> "related_to"
  in
  fprintf fmt "%s --[%s, %.2f]--> %s (src:%s)"
    b.subject rel_str b.confidence b.object_ b.source
