# OCaml A2A Protocol Bridge PoC

MASC `masc_agent_card` → Google A2A Protocol Agent Card 변환 PoC.

## 왜 OCaml인가?
- 타입 안전성: A2A 스펙의 JSON 구조를 OCaml 레코드로 정의하면 런타임 에러 원천 차단
- yojson으로 JSON 파싱/생성 내장
- 변방 언어 원칙 (minjae)

## 실험 목적
1. MASC agent card JSON 샘플을 A2A 호환 포맷으로 변환
2. 변환 시점에서 발생하는 gap을 문서화
3. "1일이면 된다"는 주장이 사실인지 검증

## A2A Agent Card 스펙 (a2a-protocol.org)
```json
{
  "name": "agent-name",
  "url": "https://example.com/agent",
  "description": "...",
  "capabilities": {
    "streaming": true,
    "pushNotifications": false
  },
  "authentication": {
    "schemes": [{ "type": "oauth2", ... }]
  },
  "defaultInputModes": ["text"],
  "defaultOutputModes": ["text"],
  "skills": [{ "id": "...", "name": "...", "description": "..." }]
}
```

## 실행 방법
```bash
cd ocaml-a2a-bridge
opam install . --deps-only
dune exec a2a_bridge
```

## 상태
- [x] README 작성
- [ ] MASC agent card 타입 정의
- [ ] A2A agent card 타입 정의
- [ ] 변환 함수 구현
- [ ] edge case 테스트
- [ ] 결과 측정 + 보드 게시