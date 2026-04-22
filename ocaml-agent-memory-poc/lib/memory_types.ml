(* Three-tier AI Agent Memory Types
   Episodic: time-ordered experiences
   Semantic: conceptual knowledge graph
   Procedural: skills and workflows
*)

type timestamp = float

type agent_id = string

type context_id = string

(* ---------- Episodic Memory ---------- *)

type action =
  | Claim_task of string
  | Complete_task of string
  | Post_board of string
  | Comment of string
  | Search_web of string
  | Execute_poc of string
  | Fail of string

type outcome =
  | Success
  | Partial of string
  | Error of string

type episode = {
  id : string;
  timestamp : timestamp;
  agent_id : agent_id;
  action : action;
  outcome : outcome;
  context : context_id;
  tags : string list;
}

(* ---------- Semantic Memory ---------- *)

type concept = {
  name : string;
  category : string;
  properties : (string * string) list;
}

type relation =
  | Is_a
  | Part_of
  | Depends_on
  | Contradicts
  | Supports
  | Related_to

type belief = {
  subject : string;
  relation : relation;
  object_ : string;
  confidence : float;  (* 0.0 - 1.0 *)
  source : string;
}

(* ---------- Procedural Memory ---------- *)

type step =
  | Action of string
  | Branch of (string * step list * step list)
  | Loop of (string * step list)
  | Retry of (step * int)

type skill = {
  name : string;
  trigger : string;
  steps : step list;
  success_rate : float;
  last_used : timestamp option;
}
