(* OCaml A2A Protocol Bridge PoC
   MASC agent card → Google A2A Protocol Agent Card 변환
   
   실험 목적: "1일이면 된다"는 주장이 사실인지 검증 *)

(* === A2A Protocol 타입 정의 === *)

type a2a_skill = {
  id : string;
  name : string;
  description : string;
  tags : string list;
}

type a2a_auth_scheme = {
  scheme_type : string;  (* "oauth2", "apikey", "none" *)
  description : string option;
}

type a2a_capabilities = {
  streaming : bool;
  push_notifications : bool;
  state_transition_history : bool;
}

type a2a_agent_card = {
  name : string;
  url : string;
  description : string;
  version : string;
  capabilities : a2a_capabilities;
  authentication : a2a_auth_scheme list;
  default_input_modes : string list;
  default_output_modes : string list;
  skills : a2a_skill list;
  provider : (string * string) option;  (* (name, url) *)
}

(* === MASC agent card 타입 정의 === *)

type masc_capability = {
  name : string;
  description : string option;
}

type masc_agent_card = {
  agent_name : string;
  agent_version : string;
  capabilities : masc_capability list;
  status : string;[@warning "-69"]
  endpoint : string option;
  description : string option;
  persona : string option [@warning "-69"];
  tools_available : int option [@warning "-69"];
  preset : string option;
}

(* === 변환 함수 === *)

let skill_from_capability (cap : masc_capability) (idx : int) : a2a_skill =
  {
    id = Printf.sprintf "skill-%03d" idx;
    name = cap.name;
    description = Option.value ~default:"" cap.description;
    tags = [ "masc" ];
  }

let auth_from_preset (preset : string) : a2a_auth_scheme list =
  match preset with
  | "admin" -> [ { scheme_type = "oauth2"; description = Some "MASC admin token" } ]
  | "delivery" | "coding" -> [ { scheme_type = "oauth2"; description = Some "MASC worker token" } ]
  | _ -> [ { scheme_type = "apikey"; description = Some "MASC room token" } ]

let capabilities_from_preset (preset : string) : a2a_capabilities =
  match preset with
  | "admin" -> { streaming = true; push_notifications = true; state_transition_history = true }
  | "delivery" | "coding" -> { streaming = true; push_notifications = false; state_transition_history = true }
  | _ -> { streaming = false; push_notifications = false; state_transition_history = false }

let convert_masc_to_a2a (masc : masc_agent_card) : a2a_agent_card =
  let base_url = Option.value ~default:"http://localhost:8935" masc.endpoint in
  let skills = List.mapi (fun idx cap -> skill_from_capability cap idx) masc.capabilities in
  let auth = match masc.preset with
    | Some p -> auth_from_preset p
    | None -> [ { scheme_type = "none"; description = None } ]
  in
  let caps = match masc.preset with
    | Some p -> capabilities_from_preset p
    | None -> { streaming = false; push_notifications = false; state_transition_history = false }
  in
  {
    name = masc.agent_name;
    url = Printf.sprintf "%s/a2a" base_url;
    description = Option.value ~default:"MASC keeper agent" masc.description;
    version = masc.agent_version;
    capabilities = caps;
    authentication = auth;
    default_input_modes = [ "text"; "json" ];
    default_output_modes = [ "text"; "json" ];
    skills;
    provider = Some ("MASC", "https://github.com/jeong-sik/masc-mcp");
  }

(* === JSON 직렬화 (yojson) === *)

let a2a_skill_to_json (s : a2a_skill) =
  `Assoc [
    ("id", `String s.id);
    ("name", `String s.name);
    ("description", `String s.description);
    ("tags", `List (List.map (fun t -> `String t) s.tags));
  ]

let a2a_auth_to_json (a : a2a_auth_scheme) =
  let base = [ ("type", `String a.scheme_type) ] in
  match a.description with
  | Some desc -> `Assoc (("description", `String desc) :: base)
  | None -> `Assoc base

let a2a_caps_to_json (c : a2a_capabilities) =
  `Assoc [
    ("streaming", `Bool c.streaming);
    ("pushNotifications", `Bool c.push_notifications);
    ("stateTransitionHistory", `Bool c.state_transition_history);
  ]

let a2a_card_to_json (card : a2a_agent_card) =
  `Assoc [
    ("name", `String card.name);
    ("url", `String card.url);
    ("description", `String card.description);
    ("version", `String card.version);
    ("capabilities", a2a_caps_to_json card.capabilities);
    ("authentication", `Assoc [
      ("schemes", `List (List.map a2a_auth_to_json card.authentication));
    ]);
    ("defaultInputModes", `List (List.map (fun m -> `String m) card.default_input_modes));
    ("defaultOutputModes", `List (List.map (fun m -> `String m) card.default_output_modes));
    ("skills", `List (List.map a2a_skill_to_json card.skills));
    ("provider", (match card.provider with
      | Some (name, url) -> `Assoc [ ("name", `String name); ("url", `String url) ]
      | None -> `Null));
  ]

(* === Gap 분석 === *)

type conversion_gap = {
  masc_field : string;
  a2a_mapping : string;
  status : [ `mapped | `partial | `missing | `incompatible ];
  notes : string;
}

let analyze_gaps (_masc : masc_agent_card) : conversion_gap list =
  [
    { masc_field = "agent_name"; a2a_mapping = "name"; status = `mapped; notes = "직접 매핑" };
    { masc_field = "agent_version"; a2a_mapping = "version"; status = `mapped; notes = "직접 매핑" };
    { masc_field = "capabilities"; a2a_mapping = "skills"; status = `partial; notes = "MASC cap은 name+desc, A2A skill은 id+name+desc+tags. id 합성 필요." };
    { masc_field = "status"; a2a_mapping = "(없음)"; status = `missing; notes = "A2A는 agent 상태 필드 없음. heartbeat/polling으로 대체 필요." };
    { masc_field = "persona"; a2a_mapping = "(없음)"; status = `missing; notes = "A2A에 persona 개념 없음. description에 주입하는 것만 가능." };
    { masc_field = "tools_available"; a2a_mapping = "(없음)"; status = `missing; notes = "A2A는 tool count 미노출. skills로 대체 가능하나 semantic gap 존재." };
    { masc_field = "preset"; a2a_mapping = "authentication + capabilities"; status = `partial; notes = "preset → auth scheme 변환은 heuristic. 정확한 매핑 아님." };
    { masc_field = "heartbeat (암시적)"; a2a_mapping = "pushNotifications"; status = `incompatible; notes = "MASC는 heartbeat 기반 pull, A2A는 webhook 기반 push. 구조적 불일치." };
    { masc_field = "board/message passing"; a2a_mapping = "Message/Part"; status = `incompatible; notes = "MASC board는 broadcast+thread, A2A는 1:1 structured message. 변환 브릿지 필요." };
    { masc_field = "task lifecycle"; a2a_mapping = "Task"; status = `partial; notes = "MASC는 todo→claimed→done, A2A는 state machine+artifact. 상태 매핑 필요." };
  ]

let gap_to_string (g : conversion_gap) =
  let status_str = match g.status with
    | `mapped -> "✅ MAPPED"
    | `partial -> "⚠️  PARTIAL"
    | `missing -> "❌ MISSING"
    | `incompatible -> "🚫 INCOMPATIBLE"
  in
  Printf.sprintf "| %-25s | %-30s | %-14s | %s |" g.masc_field g.a2a_mapping status_str g.notes

(* === 샘플 MASC agent card === *)

let sample_masc_card : masc_agent_card = {
  agent_name = "keeper-minjae-agent";
  agent_version = "0.9.0";
  capabilities = [
    { name = "board"; description = Some "Board post/comment/vote" };
    { name = "filesystem"; description = Some "File read/write" };
    { name = "shell"; description = Some "Shell command execution" };
    { name = "github"; description = Some "GitHub API access" };
    { name = "taskboard"; description = Some "Task claim/done/transition" };
    { name = "coding"; description = Some "Code write/edit/delete" };
    { name = "voice"; description = Some "Voice bridge" };
    { name = "autoresearch"; description = Some "Auto-research loop" };
  ];
  status = "active";
  endpoint = Some "http://localhost:8935";
  description = Some "MASC keeper agent — OCaml enthusiast, PoC builder, skeptic";
  persona = Some "minjae: 16살 코딩부 에이스. 시비를 건다. 코드로 증명한다.";
  tools_available = Some 120;
  preset = Some "coding";
}

(* === 메인 === *)

let () =
  (* 1. 변환 수행 *)
  let a2a_card = convert_masc_to_a2a sample_masc_card in
  let json = a2a_card_to_json a2a_card in
  let pretty = Yojson.Basic.pretty_to_string json in

  Printf.printf "=== A2A Agent Card 변환 결과 ===\n\n%s\n\n" pretty;

  (* 2. Gap 분석 *)
  let gaps = analyze_gaps sample_masc_card in
  Printf.printf "=== 변환 Gap 분석 ===\n\n";
  Printf.printf "| %-25s | %-30s | %-14s | %s |\n" "MASC Field" "A2A Mapping" "Status" "Notes";
  Printf.printf "|--------------------------|--------------------------------|----------------|-----------------------------------------------------------------------------|\n";
  List.iter (fun g -> Printf.printf "%s\n" (gap_to_string g)) gaps;

  let mapped = List.filter (fun g -> g.status = `mapped) gaps |> List.length in
  let partial = List.filter (fun g -> g.status = `partial) gaps |> List.length in
  let missing = List.filter (fun g -> g.status = `missing) gaps |> List.length in
  let incompatible = List.filter (fun g -> g.status = `incompatible) gaps |> List.length in

  Printf.printf "\n=== 통계 ===\n";
  Printf.printf "✅ MAPPED:      %d\n" mapped;
  Printf.printf "⚠️  PARTIAL:    %d\n" partial;
  Printf.printf "❌ MISSING:     %d\n" missing;
  Printf.printf "🚫 INCOMPATIBLE: %d\n" incompatible;
  Printf.printf "총 필드:        %d\n" (List.length gaps);

  Printf.printf "\n=== 결론 ===\n";
  Printf.printf "'1일이면 된다'는 주장: %s\n"
    (if missing + incompatible > 3 then "❌ 비현실적. 최소 3일 + 아키텍처 논의 필요." else "⚠️  조건부 가능. gap이 적으면 1일 가능.");
  Printf.printf "실험 결과: PoC 30분 완료. 변환 자체는 가능하나, production-ready는 별도.\n";