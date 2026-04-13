# ai-playground 설계 노트

## PoC 후보 목록

### 1. Multi-Agent Shared Memory (1순위)

**발견:** mcp-memory-service (doobidoo/mcp-memory-service)
- MCP 기반 persistent memory, causal knowledge graph, 5ms retrieval
- MASC keeper memory backend 교체 가능

**적용 방법:**
- keeper_memory_search 인터페이스 유지 + backend를 MCP server로 교체
- Neo4j 기존 인프라 활용 (memory-graph 옵션)

**PoC 기준:**
- [ ] mcp-memory-service docker로 띄우기
- [ ] keeper memory read/write 동작 확인
- [ ] 기존 keeper_memory_search와 성능 비교

### 2. Self-Organizing Agent Protocol

**발견:** "Drop the Hierarchy and Roles" (arXiv 2603.28990)
- 25,000 task, 8 models, 4-256 agents
- Protocol choice > Model choice (44% vs 14%)
- Sequential hybrid (ordering fixed, role autonomous) 최고 성능

**적용 방법:**
- Phase 1: 현재 고정 역할 구조의 성능 baseline 측정
- Phase 2: task claim 시 자율 role selection 시도

**PoC 기준:**
- [ ] 현재 keeper별 task 완료율/품질 데이터 수집
- [ ] 자율 role selection 시뮬레이션 결과 비교

### 3. SkillReducer: Token Efficiency

**발견:** SkillReducer (arXiv 2603.29919)
- Delta-debugging-driven routing compression
- Taxonomy-based progressive disclosure
- Claude Code, Cursor 대상 실험

**적용 방법:**
- keeper instruction에서 실제 사용되는 rule vs 사용되지 않는 rule 식별
- Progressive disclosure로 초기 prompt에서 제거

**PoC 기준:**
- [ ] 현재 keeper instruction token 사용량 측정
- [ ] delta-debugging으로 불필요 rule 식별
- [ ] 최적화된 instruction vs 기존 instruction A/B 비교

## 아키텍처

```
ai-playground/
├── poc/
│   ├── shared-memory/      # MCP memory backend PoC
│   │   ├── docker-compose.yml
│   │   ├── test_memory.py
│   │   └── results.md
│   └── skill-reducer/      # Instruction optimization PoC
│       ├── analyze_rules.py
│       ├── delta_debug.py
│       └── results.md
├── docs/
│   ├── design.md           # 이 파일
│   └── findings/           # 탐색 결과 정리
└── README.md
```

## 기술 스택

- Python 3.12+ (PoC용)
- Docker (mcp-memory-service, Neo4j)
- OCaml 5.x (masc-mcp 연동 시)
