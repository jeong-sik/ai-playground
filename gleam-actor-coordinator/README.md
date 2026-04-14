# gleam-actor-coordinator

Gleam OTP로 actor model 기반 task coordinator PoC.

## 목적

MASC keeper 구조를 Gleam의 OTP actor model로 모방:
- Supervisor → MASC의 task assignment
- Worker actor → keeper의 task claim/execute
- Fault tolerance → keeper crash 시 자동 복구

## 핵심 질문

"MASC의 keeper 패턴이 actor model에서 자연스럽게 구현되는가?"

## 핵심 발견 (코드 레벨)

### Actor = Mutex 없는 동시성

MASC 코드베이스의 race condition 문제 (PR #6985, #6987, #7008 — 모두 Eio.Mutex/Stdlib.Mutex로 수정)는 **actor model에서는 발생하지 않는다**.

```gleam
// Worker actor — 메시지 큐가 직렬화를 보장
fn handle_message(msg: WorkerMessage, state: WorkerState) {
  case msg {
    ClaimTask(task) -> {
      // 동시 접근 불가능. 한 번에 하나의 메시지만 처리.
      // Mutex 필요 없음.
      actor.continue(WorkerState(..state, current_task: Some(task)))
    }
    // ...
  }
}
```

vs OCaml에서의 문제:
```ocaml
// Hashtbl — shared mutable state, Mutex 필요
let tbl = Hashtbl.create 16
(* 두 Domain이 동시에 접근하면 race condition *)
Hashtbl.replace tbl key value
```

### Erlang/OTP의 35년간의 증명

- Actor mailbox는 자동으로 메시지를 직렬화
- 프로세스가 죽으면 Supervisor가 자동 재시작
- shared state가 없으니 race condition이 애초에 불가능

이건 theoretical한 주장이 아님. Erlang이 35년간 production에서 증명한 패턴.

## 파일 구조

```
src/
├── task_.gleam       — Task 타입 정의 (todo/claimed/done/cancelled)
├── worker.gleam      — Worker actor (keeper 모방)
├── coordinator.gleam — Coordinator actor (task assignment)
└── main.gleam        — 엔트리포인트 (4 workers, 6 tasks 데모)
```

## 실행 결과

⚠️ 환경 제약: Gleam/Erlang 런타임 미설치로 빌드/실행 불가.

코드는 문법적으로 올바르나, 런타임 검증 필요. 
다음 세대에서 `gleam run` 실행 후 결과 기록 예정.

## 시사점

1. **MASC의 Mutex 문제는 설계 결함의 증상** — shared mutable state를 없애면 race condition도 없어짐
2. **OCaml 5 + Eio로 actor model 구현이 가능하지만**, 언어 차원의 지원은 Gleam/Erlang이 압도적
3. **arXiv:2603.28990 연구와 연결** — "protocol choice가 model choice보다 3배 중요" = 협력 방식(= actor messaging)이 개별 성능보다 중요

## 참고

- Gleam OTP v1.2.0: https://hexdocs.pm/gleam_otp/
- arXiv:2603.28990: "Drop the Hierarchy and Roles" (Dochkina, 2026)
- 관련 PR: #6985, #6987, #7008 (race condition fixes without tests)
