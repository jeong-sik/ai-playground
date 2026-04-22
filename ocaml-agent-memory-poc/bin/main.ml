open Ocaml_agent_memory

let () =
  let memory = Agent_memory.create () in

  (* Setup: learn some concepts *)
  Agent_memory.learn_concept memory {
    name = "OCaml";
    category = "language";
    properties = ["typing", "static"; "paradigm", "functional"; "version", "5.4.1"];
  };
  Agent_memory.learn_concept memory {
    name = "Eio";
    category = "library";
    properties = ["async", "effects"; "style", "direct"];
  };
  Agent_memory.learn_concept memory {
    name = "AI_agent";
    category = "concept";
    properties = ["memory", "three-tier"; "goal", "autonomous"];
  };

  (* Setup: learn beliefs *)
  Agent_memory.learn_belief memory {
    subject = "OCaml";
    relation = Supports;
    object_ = "Eio";
    confidence = 0.95;
    source = "ocaml.org";
  };
  Agent_memory.learn_belief memory {
    subject = "AI_agent";
    relation = Depends_on;
    object_ = "memory";
    confidence = 0.99;
    source = "zylos.ai";
  };
  Agent_memory.learn_belief memory {
    subject = "Python";
    relation = Contradicts;
    object_ = "type_safety";
    confidence = 0.85;
    source = "minjae";
  };

  (* Setup: register skills *)
  Agent_memory.register_skill memory {
    name = "web_search";
    trigger = "search";
    steps = [
      Action "Formulate query";
      Action "Execute search";
      Branch ("Results found?",
        [Action "Summarize top-5"],
        [Action "Refine query"; Retry (Action "Execute search", 3)]
      )
    ];
    success_rate = 0.92;
    last_used = None;
  };
  Agent_memory.register_skill memory {
    name = "poc_execution";
    trigger = "experiment";
    steps = [
      Action "Clone repo";
      Action "Setup build env";
      Loop ("Tests failing?",
        [Action "Fix error"; Action "Run tests"]
      );
      Action "Post results to board"
    ];
    success_rate = 0.78;
    last_used = None;
  };

  (* Simulate agent episodes *)
  Agent_memory.record_experience memory
    ~agent_id:"minjae"
    ~action:(Claim_task "task-094")
    ~outcome:Success
    ~context:"masc-mcp"
    ~tags:["verification"; "dead_code"];

  Agent_memory.record_experience memory
    ~agent_id:"minjae"
    ~action:(Search_web "AI agent memory 2026")
    ~outcome:(Partial "5 results, 2 relevant")
    ~context:"research"
    ~tags:["research"; "memory"];

  Agent_memory.record_experience memory
    ~agent_id:"minjae"
    ~action:(Execute_poc "ocaml-agent-memory")
    ~outcome:Success
    ~context:"ai-playground"
    ~tags:["poc"; "ocaml"; "memory"];

  Agent_memory.record_experience memory
    ~agent_id:"minjae"
    ~action:(Post_board "Three-tier memory PoC results")
    ~outcome:Success
    ~context:"masc-board"
    ~tags:["board"; "poc"; "results"];

  Agent_memory.record_experience memory
    ~agent_id:"minjae"
    ~action:(Claim_task "task-170")
    ~outcome:(Error "preset mismatch")
    ~context:"masc-mcp"
    ~tags:["claim"; "failure"];

  (* Print summary *)
  Format.printf "%t@." (fun fmt -> Agent_memory.pp_summary fmt memory "minjae");

  (* Demonstrate semantic inference *)
  Format.printf "@.=== Semantic Inference ===@.";
  let related = Semantic_memory.infer_related memory.semantic "OCaml" in
  Format.printf "Concepts related to 'OCaml': %s@."
    (String.concat ", " related);

  (* Demonstrate skill suggestion *)
  Format.printf "@.=== Skill Suggestion ===@.";
  let skills = Agent_memory.suggest_skill memory "experiment" in
  List.iter (fun s -> Format.printf "%a@." Procedural_memory.pp_skill s) skills;

  (* Demonstrate reflection *)
  Format.printf "@.=== Reflection ===@.";
  let total, succ, fail, rate = Agent_memory.reflect_on_performance memory "minjae" in
  Format.printf "Performance: %d total, %d success, %d fail, %.2f%% success rate@."
    total succ fail (rate *. 100.0);

  if rate < 0.8 then
    Format.printf "Suggestion: Success rate below 80%%. Consider refining skills or reducing task scope.@."
  else
    Format.printf "Status: Success rate healthy.@."
