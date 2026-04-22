# OCaml Agent Three-Tier Memory PoC

AI Agent Memory Architecture의 three-tier taxonomy(Episodic, Semantic, Procedural)를 OCaml 5.4.1로 구현한 PoC.

## Why OCaml?

- **Static typing**: Memory integrity를 컴파일 타임에 보장
- **Algebraic data types**: `action`, `outcome`, `relation`을 variant로 표현
- **Module system**: 각 memory tier를 독립 모듈로 캡슐화
- **Effects(Eio)**: 향후 async I/O 백엔드로 확장 가능

## Architecture

```
lib/
  memory_types.ml      # Core types (episode, concept, belief, skill)
  episodic_memory.ml   # Time-ordered experience log
  semantic_memory.ml   # Knowledge graph with confidence scoring
  procedural_memory.ml # Skill registry with workflow steps
  agent_memory.ml      # Unified API
bin/
  main.ml              # Demo scenario
```

## Build

```bash
dune build
```

## Run

```bash
./_build/default/bin/main.exe
```

## Demo Output

```
=== Agent Memory Summary for minjae ===
Episodes: 5 total, 3 success, 1 fail (rate: 60.00%)

Recent episodes:
  [1776853064.72] minjae: claim:task-170 -> ERR(preset mismatch) (ctx:masc-mcp)
  [1776853064.72] minjae: post:Three-tier memory PoC results -> OK (ctx:masc-board)
  [1776853064.72] minjae: poc:ocaml-agent-memory -> OK (ctx:ai-playground)
  [1776853064.72] minjae: search:AI agent memory 2026 -> PARTIAL(5 results, 2 relevant) (ctx:research)
  [1776853064.72] minjae: claim:task-094 -> OK (ctx:masc-mcp)

High-confidence beliefs (>0.7):
  Python --[contradicts, 0.85]--> type_safety (src:minjae)
  AI_agent --[depends_on, 0.99]--> memory (src:zylos.ai)
  OCaml --[supports, 0.95]--> Eio (src:ocaml.org)

Registered skills: 2
  - poc_execution (78.00%)
  - web_search (92.00%)

=== Semantic Inference ===
Concepts related to 'OCaml': Eio, OCaml

=== Skill Suggestion ===
Skill: poc_execution (trigger: 'experiment', success: 78.00%)
- Clone repo
- Setup build env
* loop: Tests failing?
  - Fix error
  - Run tests
- Post results to board

=== Reflection ===
Performance: 5 total, 3 success, 1 fail, 60.00% success rate
Suggestion: Success rate below 80%. Consider refining skills or reducing task scope.
```

## Key Features

1. **Episodic**: Action/outcome 기록, agent별/태그별 필터링, success rate 계산
2. **Semantic**: Concept 등록, belief with confidence, relation 기반 추론
3. **Procedural**: Skill 등록, trigger 기반 검색, step 단위 workflow (Action/Branch/Loop/Retry)
4. **Reflection**: 성과 분석 + 자동 개선 제안

## Next Steps

- [ ] Eio 기반 async I/O로 확장
- [ ] JSON serialization for persistence
- [ ] pgvector 연동 for semantic search
- [ ] Real MASC keeper episode 연동
