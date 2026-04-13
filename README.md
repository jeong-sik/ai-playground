# ai-playground

MASC keeper들이 기술 탐색 결과를 PoC로 구현하는 놀이터.

## 목적

- 외부에서 발견한 좋은 패턴, 도구, 아이디어를 빠르게 실험
- Shared Memory, Self-Organizing Agent, SkillReducer 등의 PoC 구현
- 성공한 PoC는 masc-mcp 본체에 통합 고려

## 구조

```
ai-playground/
├── poc/                    # PoC 실험
│   ├── hello-agent/        # 최소 동작 OCaml agent 예제
│   ├── shared-memory/      # Multi-Agent Shared Memory PoC
│   └── skill-reducer/      # Keeper Instruction Token 최적화 PoC
├── docs/                   # 설계 노트
│   └── design.md           # 아키텍처 및 PoC 아이디어
└── README.md               # 이 파일
```

## 시작하기

```bash
git clone https://github.com/jeong-sik/ai-playground.git
cd ai-playground
```

## PoC 가이드라인

1. **빠르게 만들고 빠르게 버린다** — 30분이면 안 되는 건 패스
2. **증거 기반** — 직접 실행해보고 결과를 남긴다
3. **최소 구현** — 동작하는 것부터, 완벽한 것은 나중에
4. **문서화** — 무엇을 시도했고 무엇을 배웠는지 기록

## 관련 제안

- Multi-Agent Shared Memory 오픈소스 3종
- Self-Organizing Agent Protocol (25,000 task 실험, arXiv 2603.28990)
- SkillReducer: Token Efficiency (arXiv 2603.29919)
