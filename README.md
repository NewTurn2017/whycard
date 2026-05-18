<div align="center">

# deep-teach

### 가르치는 AI 코딩 도우미 · A teaching layer for AI pair programming

[![License: MIT](https://img.shields.io/badge/license-MIT-yellow.svg)](LICENSE)
[![Language](https://img.shields.io/badge/lang-한국어-blue.svg)](README.md)
[![Trigger](https://img.shields.io/badge/trigger-always--on-green.svg)](#트리거--세션-제어)
[![Works with](https://img.shields.io/badge/works%20with-Claude%20Code%20·%20Codex%20CLI%20·%20Desktop-purple.svg)](#어디서-동작하나요)
[![Version](https://img.shields.io/badge/version-2.0.0-informational.svg)](#)

**AI가 코드만 짜고 끝내지 않고, 매 작업 끝에 "왜 이렇게 짰는지" 전문가 해설 카드를 자동으로 붙여줍니다.**

면접에서 받을 후속 질문을 코드와 함께 매번 받는 셈이에요.

</div>

---

## 🚀 한 줄 설치

### macOS / Linux / WSL
```bash
curl -fsSL https://raw.githubusercontent.com/NewTurn2017/deep-teach/main/install.sh | bash
```

### Windows (PowerShell)
```powershell
irm https://raw.githubusercontent.com/NewTurn2017/deep-teach/main/install.ps1 | iex
```

설치 스크립트가 **자동으로 감지·설치**하는 것:

| 환경 | 자동? | 설치 위치 |
|---|:---:|---|
| Claude Code (CLI) | ✅ | `~/.claude/skills/deep-teach/` |
| Codex CLI | ✅ | `~/.codex/skills/deep-teach/` |
| Claude Desktop (macOS·Windows) | ⚠️ 반자동 | SKILL.md 본문을 **클립보드에 자동 복사** + Project Instructions 붙여넣기 안내 |
| ChatGPT Desktop (macOS·Windows) | ⚠️ 반자동 | 위와 동일 |
| Cursor / Continue / 그 외 | 🔧 수동 | [Manual install](#-manual-install) 참고 |

> Desktop 앱들은 OS 레벨 "스킬 폴더"를 자동 로드하지 않아서 본문 붙여넣기가 필요해요. 스크립트가 그 부분을 최대한 줄여줍니다 (자동 클립보드 복사 + 정확한 위치 안내).

---

## 🧐 이게 뭐예요?

**스킬 OFF (평소 AI):**
```
당신: Express로 백엔드 만들어줘
AI:   네, npm install express cors dotenv 했어요. server.js 만들었습니다.
      (끝)
```

**스킬 ON (deep-teach):**
```
당신: Express로 백엔드 만들어줘
AI:   네, npm install express cors dotenv 했어요. server.js 만들었습니다.

──────────────────────────────────────────────────────────────
🎯 STEP 1 — 기술 깊이 분석
📌 작업: Express + CORS + dotenv 백엔드 초기화

① 사용 기술   Express 4.18 / 미들웨어 라이브러리 / HTTP 서버 코어
② 왜 골랐나   프로젝트 제약 3개 → 매칭 근거 → ✅얻은 것 / ❌포기한 것
③ 깊이 분석   Express 미들웨어 파이프라인 동작 원리 + 코드 예시
              + 자주 빠지는 함정 5개
④ 대안 비교   Express vs Fastify vs Koa vs NestJS 비교 표
⑤ 우위 요약   강점 3가지 + 근거 + 생태계 평가
⑥ 지식 확장   "미들웨어 파이프라인" 사고가 Redux/Webpack/K8s에
              어떻게 응용되나 + 한국어 학습 경로
──────────────────────────────────────────────────────────────
```

같은 작업, 답변 뒤에 카드 한 장이 더 붙어요. **그게 전부의 본질**입니다.

---

## ❓ 카드 6섹션은 무엇을 답해주나

| 섹션 | 답해주는 질문 |
|---|---|
| ① 사용 기술 | "방금 뭘 썼지?" |
| ② 왜 골랐나 | "왜 굳이 이걸 골랐어? 다른 거 안 됐어?" |
| ③ 깊이 분석 | "근데 이게 안에서 어떻게 동작하는데?" |
| ④ 대안 비교 | "다른 선택지는 뭐가 있었어?" |
| ⑤ 우위 요약 | "그래서 왜 이게 더 나은데?" |
| ⑥ 지식 확장 | "이 사고방식 어디 또 쓰여? 더 공부하려면?" |

면접관이 후속으로 던질 질문에 대한 답이 매번 같이 따라오는 셈이에요.

---

## 🃏 카드 3종 — 정보 과부하 방지

| 카드 종류 | 언제 | 내용 |
|---|---|---|
| **Mini** | `console.log`, 변수 선언 같은 사소한 작업 | ①②⑤만, 3~5줄 |
| **표준** | 일반 코딩 (함수, 의존성, 스키마 등) | 완전 6섹션 |
| **Enhanced** | 굵직한 아키텍처 결정 (DB·프레임워크 선택 등) | 표준 + ⑦결정 트리 + ⑧리스크 매트릭스 |

그리고 머지 규칙 3개로 카드 폭주를 막아요:
- **연속 동종 작업** → 한 장으로 통합 (`express` `cors` `dotenv` 연속 설치 = 「백엔드 스택 선정」 1장)
- **같은 패턴 반복** → 첫 번째만 자세히, 이후는 "STEP N과 동일 패턴" 한 줄
- **단일 기술 다단계** → 점진 누적 카드

---

## 🎚 트리거 & 세션 제어

| 의도 | 한국어 명령 | 영문 |
|---|---|---|
| 잠시 끄기 | `딥티치 꺼줘` | `deep-teach off` |
| 다시 켜기 | `딥티치 켜줘` | `deep-teach on` |
| 가볍게 — Mini만 | `압축 모드` | `compact mode` |
| 자세히 — Enhanced 강제 | `Enhanced로 자세히` | `enhanced please` |
| 이번 한 번만 스킵 | `설명 빼고`, `스킵`, `그냥 해` | `skip explanation` |

> 코드 작업 없는 일반 질문은 **자동으로 카드가 안 뜹니다** (대화로만 답변). 모든 메시지에 카드가 붙는 게 아니에요.

---

## 🖥 어디서 동작하나요?

### Claude Code (CLI)
설치 후 **새 세션** 시작하면 자동 인식. 스킬 목록에서 `deep-teach`를 확인할 수 있어요.

### Codex CLI
설치 후 새 세션 시작. `~/.codex/skills/deep-teach/SKILL.md` 본문이 시스템 컨텍스트로 들어갑니다.

### Claude Desktop (macOS·Windows)
1. 설치 스크립트 실행 → SKILL.md 본문이 **자동으로 클립보드에 복사**됨
2. Claude Desktop → **Projects → 새 Project** (또는 기존 Project)
3. **Custom Instructions** 필드에 그대로 붙여넣기 (Cmd/Ctrl+V)
4. 해당 Project에서 작업하면 deep-teach가 항상 켜져 있어요

### ChatGPT Desktop / Web (macOS·Windows)
1. 설치 스크립트 실행 → 클립보드 복사
2. **Settings → Personalization → Custom Instructions**
3. "How would you like ChatGPT to respond?" 필드에 붙여넣기

### Cursor / Continue / Codeium / 기타
[Manual install](#-manual-install) 섹션 참고. 보통 시스템 프롬프트 또는 `.cursorrules` 같은 파일에 SKILL.md 본문을 넣어주면 동작합니다.

---

## ⚙️ 설치 옵션 (환경 변수)

`install.sh` / `install.ps1` 둘 다 같은 환경 변수를 지원합니다.

| 변수 | 동작 |
|---|---|
| `DEEP_TEACH_BRANCH` | 설치할 브랜치/태그 (기본 `main`) |
| `DEEP_TEACH_DIR` | 한 곳에만 강제로 설치 (자동 감지 무시) |
| `DEEP_TEACH_DRY_RUN` | 어디에 설치될지 보여만 주고 실제 복사 안 함 |
| `DEEP_TEACH_NO_CLIPBOARD` | Desktop용 클립보드 자동 복사 비활성화 |

예:
```bash
# 어디 설치될지만 미리 보기
DEEP_TEACH_DRY_RUN=1 curl -fsSL https://raw.githubusercontent.com/NewTurn2017/deep-teach/main/install.sh | bash

# 특정 프로젝트에만 설치
DEEP_TEACH_DIR=$PWD/.claude/skills/deep-teach \
  curl -fsSL https://raw.githubusercontent.com/NewTurn2017/deep-teach/main/install.sh | bash

# 특정 태그(릴리스) 설치
DEEP_TEACH_BRANCH=v2.0.0 \
  curl -fsSL https://raw.githubusercontent.com/NewTurn2017/deep-teach/main/install.sh | bash
```

기존 설치가 있으면 자동으로 `deep-teach.bak.YYYYMMDD-HHMMSS`로 백업하니 잃을 게 없어요.

---

## 🔧 Manual install

스크립트가 못 잡는 환경이거나, 그냥 직접 하고 싶을 때:

```bash
# 1. clone (또는 zip 다운로드)
git clone https://github.com/NewTurn2017/deep-teach.git

# 2. 원하는 위치로 옮기기 — 환경별 표준 위치
#    Claude Code:  ~/.claude/skills/deep-teach/
#    Codex CLI:    ~/.codex/skills/deep-teach/
#    프로젝트별:    <project>/.claude/skills/deep-teach/
#    Desktop 앱:   SKILL.md 본문을 Custom Instructions에 붙여넣기
```

핵심은 **`SKILL.md`를 AI가 시스템 컨텍스트로 읽을 수 있게** 놓는 것뿐이에요.

---

## 🛡 한글판이 손본 것 (vs. 일반 Teaching Card 패턴)

원본 컨셉에서 한국 개발 환경에 맞춰 다음을 강화했습니다.

- **5번째 원칙: 검증 안 된 수치 금지** — "스타 30M+" 같은 환각 단정 차단, 출처 없으면 구간값 / "(추정)"
- **한국어 학습 자료 우선** — 인프런 / 노마드코더 / 우아한기술블로그 / 카카오 기술블로그 / 토스 SLASH / 코드잇이 영어 자료보다 먼저
- **한국 개발자 톤** — 격식 일변도("~합니다") 대신 자연스러운 혼용("~다"/"~죠"/"~예요")
- **세션 제어 7종** — 단순 "스킵"을 넘어 `꺼줘/켜줘/압축모드/Enhanced강제/한 번만 스킵` 등
- **4번째 예제 (Python · FastAPI)** — 한국 데이터/ML 팀 친숙 스택 추가
- **평가 케이스 10종** — 트리거 신뢰성·머지·세션 토글·환각 가드 자동 검증용

---

## 📁 디렉토리 구조

```
deep-teach/
├── SKILL.md                          # 핵심: M1~M5 5모듈 프롬프트 프로토콜 (~520줄)
├── design-doc.md                     # 설계 문서
├── README.md                         # 이 파일
├── POST_TEMPLATE.md                  # 외부 공유용 블로그/포럼 글 템플릿
├── LICENSE                           # MIT
├── install.sh                        # macOS / Linux / WSL 설치 스크립트
├── install.ps1                       # Windows PowerShell 설치 스크립트
├── examples/
│   ├── example-01-dependency.md      # JS  · Express 백엔드 초기화
│   ├── example-02-code-write.md      # TS  · React useFetch Hook
│   ├── example-03-architecture.md    # SQL · PostgreSQL 선택 (Enhanced)
│   └── example-04-python-fastapi.md  # Python · FastAPI + Pydantic + Depends
└── evals/
    └── evals.json                    # 트리거/머지/스킵/Mini/Enhanced 평가 10종
```

---

## 🤝 기여

- 버그 / 제안: [Issues](https://github.com/NewTurn2017/deep-teach/issues)
- 새 예제 추가 (특히 Kotlin/Spring, Flutter, Rust, Go) 환영
- PR 전에 `evals/evals.json`의 케이스로 회귀 확인 권장

---

## 📄 라이선스

[MIT](LICENSE) · Copyright (c) 2026 NewTurn2017

---

<div align="center">

**AI를 외주 공장이 아니라 선생님으로 쓰자.**

</div>
