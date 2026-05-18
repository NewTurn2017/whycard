# Few-Shot 예시 4: 코드 작성 시나리오 (Python · FastAPI)

> **시나리오:** FastAPI로 사용자 조회 엔드포인트 구현, 요청·응답 모델 분리 + DB 세션 의존성 주입
> **작업:** `GET /users/{user_id}` 엔드포인트 + Pydantic 모델 + `Depends(get_db)`
> **카드 종류:** 표준 Teaching Card
> **선택 이유:** 기존 3개 예제(Node/JS, React, PostgreSQL)와 다른 언어·다른 패러다임(Python + 타입힌트 기반 DI)을 한국 개발 현장 친숙 스택으로 보여주기

---

## 사용자 요청

> FastAPI로 사용자 조회 API 만들어줘. ID로 한 명 조회, SQLAlchemy로 DB 붙이고, 응답에선 비밀번호 같은 민감 필드 빼야 해.

## AI 일반 답변

`GET /users/{user_id}` 엔드포인트를 만들게요. 핵심 패턴은 3가지:

- **요청·응답 모델 분리** (Pydantic) — DB 모델과 클라이언트 응답이 다른 스키마. 비밀번호 같은 필드는 응답 스키마에서 제외.
- **DB 세션 의존성 주입** (`Depends(get_db)`) — 요청마다 새 세션, 응답 후 자동 닫힘.
- **404 명시적 응답** — 사용자 없으면 `HTTPException(404)`로 명확히.

## AI 실행

`app/schemas.py`, `app/database.py`, `app/main.py` 생성:

```python
# app/schemas.py
from pydantic import BaseModel, EmailStr, ConfigDict
from datetime import datetime

class UserBase(BaseModel):
    email: EmailStr
    name: str

class UserCreate(UserBase):
    password: str                # 요청에만 있음

class UserRead(UserBase):         # 응답 전용, password 없음
    id: int
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)  # ORM 객체 → Pydantic 자동 변환

# app/database.py
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, Session

engine = create_engine("postgresql://user:pw@localhost/db", pool_pre_ping=True)
SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False)

def get_db() -> Session:
    """요청 단위 DB 세션. yield 다음 줄이 응답 후 자동 실행되어 close."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

# app/main.py
from fastapi import FastAPI, Depends, HTTPException, status
from sqlalchemy.orm import Session
from . import schemas
from .database import get_db
from .models import User  # SQLAlchemy ORM 모델

app = FastAPI()

@app.get("/users/{user_id}", response_model=schemas.UserRead)
def read_user(
    user_id: int,
    db: Session = Depends(get_db),   # 세션 주입
) -> User:
    user = db.query(User).filter(User.id == user_id).first()
    if user is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="user not found")
    return user                       # ORM 객체 → UserRead로 자동 직렬화
```

---

🎯 **STEP 1 — 기술 깊이 분석**

📌 **작업:** FastAPI 단일 사용자 조회 엔드포인트 구현 — Pydantic 요청·응답 모델 분리 + SQLAlchemy 세션 의존성 주입 + 404 명시

---

### ① 🛠️ 사용 기술

| 속성 | 내용 |
|------|------|
| **기술** | FastAPI 0.110+ / Pydantic 2.x / SQLAlchemy 2.x |
| **분류** | 비동기 Web 프레임워크 / 타입 기반 검증 라이브러리 / ORM |
| **역할** | FastAPI가 라우팅·검증·OpenAPI 자동 문서. Pydantic이 입력·출력 스키마와 데이터 검증. SQLAlchemy가 DB 세션과 ORM. 셋의 결합이 "타입 힌트 → 런타임 검증 → 자동 문서화" 일관 사슬을 만듦. |

### ② 💡 왜 골랐나

**프로젝트 제약:**
- Python 팀, 데이터/ML 도구와 같은 런타임 공유 필요 (스택 제약)
- 응답 스키마에 민감 필드(password 등)가 새어 나가면 안 됨 (보안 제약)
- 프론트와의 계약 흐려지면 안 됨 — 스키마가 코드와 한 곳에 있어야 (계약 제약)
- API 문서를 따로 안 쓰고도 자동 생성되면 좋음 (생산성 제약)

**매칭 근거:**

| 제약 | 충족 방식 |
|------|---------|
| Python 스택 | FastAPI/Pydantic/SQLAlchemy 모두 Python, ML 라이브러리(NumPy/Pandas/Torch)와 같은 가상환경 공유 |
| 민감 필드 누출 방지 | `response_model=UserRead`로 명시한 응답 스키마만 직렬화. ORM에 password 있어도 응답에 안 들어감 |
| 코드와 스키마 한 곳에 | Pydantic 모델 = 코드 = 스키마 = OpenAPI 문서. 분리 안 됨 |
| 자동 문서화 | FastAPI가 모든 엔드포인트의 입력/출력 스키마를 읽어 `/docs`(Swagger UI)와 `/redoc` 자동 생성 |

**Trade-off:**
```
✅ 얻은 것: 타입 힌트가 곧 런타임 검증 + 자동 문서. 코드 한 번에 3개 효과
❌ 포기한 것:
   - Django의 풍부한 어드민/인증/ORM 패키지 묶음
   - Flask의 더 작은 코어 + 더 자유로운 구조
   - Node.js 진영의 npm 풀스택 생태계
⚖️ 이 교환이 가치 있는 이유:
   "타입 힌트 한 번 = 검증·문서·IDE 자동완성 동시 획득"의 생산성이 매우 큼.
   Pydantic v2는 Rust 코어라 검증 속도도 충분.
```

### ③ 📚 기술 깊이 분석

#### 【핵심 원리 — FastAPI의 "타입 힌트 = 런타임 계약"】

대다수 언어의 타입 힌트는 컴파일/린트 단계에만 동작한다. FastAPI는 다르다.

```
요청이 들어오면 FastAPI가 하는 일:

1. 함수 시그니처를 읽는다
   def read_user(user_id: int, db: Session = Depends(get_db)) -> User: ...

2. 각 인자의 출처를 결정한다 (해석 규칙)
   - URL 경로에 `{user_id}` 있고 인자명도 user_id → 경로 매개변수
   - 기본값이 Depends(...) → 의존성 주입
   - Pydantic BaseModel → 요청 본문(JSON)
   - 기본값 있는 단순 타입 → 쿼리 매개변수

3. 경로 매개변수 `"42"` (str) → int 캐스팅 시도
   실패하면 422 Unprocessable Entity 자동 응답

4. 의존성을 해소한다
   - get_db()를 호출, yield 값을 받음
   - 함수 호출 후 yield 다음 줄로 돌아가 close

5. 함수 실행, 반환값을 받음
   - 반환이 ORM 객체이고 response_model이 UserRead라면
   - Pydantic이 `from_attributes=True`로 자동 변환 후 직렬화
```

**핵심 통찰:** 타입 힌트가 "선언"이 아니라 "**실행 계약**"이다. 타입 힌트만 적으면 검증·문서·자동완성·DI 모두 따라온다.

내부적으로 FastAPI는 함수 시그니처를 `inspect`로 분석하고 Pydantic Field로 변환해 캐시. Pydantic v2는 그 검증을 Rust(pydantic-core) 위에서 돌린다.

#### 【주요 개념】

**개념 1: 요청·응답 모델 분리 (UserCreate vs UserRead)**

같은 도메인 객체라도 "들어오는 모양"과 "나가는 모양"은 다르다. 같은 클래스로 묶으면 사고가 난다.

```python
# ❌ 같은 모델 재사용 — password가 응답에 새어 나갈 수 있음
class User(BaseModel):
    id: int
    email: str
    password: str        # ← 응답 직렬화 시 같이 나감!

# ✅ 명시적 분리
class UserCreate(BaseModel):   # 요청 전용
    email: str
    password: str

class UserRead(BaseModel):     # 응답 전용 — password 없음
    id: int
    email: str

# FastAPI에서 response_model로 강제
@app.get("/users/{id}", response_model=UserRead)
def get(id: int): ...
# ↑ 함수가 password 가진 객체를 반환해도 응답에선 빠짐
```

**개념 2: `Depends`와 yield 기반 라이프사이클**

`Depends`는 단순 함수 호출이 아니라 **요청 스코프 의존성 그래프 해결**이다.

```python
def get_db():
    db = SessionLocal()
    try:
        yield db           # ← 여기까지가 "셋업"
    finally:
        db.close()         # ← 여기가 "정리". 요청 끝나면 자동 호출

@app.get("/users/{id}")
def read_user(
    id: int,
    db: Session = Depends(get_db),  # 요청마다 새 세션
):
    ...
# 요청 처리 흐름:
# 1) get_db() 호출 → SessionLocal() → try의 yield까지 도달 → db 객체 주입
# 2) read_user 본문 실행
# 3) 응답 생성 후 → yield 다음 줄(finally) 실행 → db.close()
```

**왜 이 패턴이 중요한가:**
- 매 요청마다 새 세션 → 트랜잭션 격리
- 응답 후 자동 close → 커넥션 누수 방지
- 의존성 캐시 가능 (`Depends(use_cache=True)`로 한 요청 내 중복 호출 회피)
- 테스트 시 `app.dependency_overrides[get_db] = get_test_db`로 손쉽게 교체

**개념 3: Pydantic v2의 `from_attributes` (구 `orm_mode`)**

```python
class UserRead(BaseModel):
    id: int
    email: str
    model_config = ConfigDict(from_attributes=True)

# DB에서 가져온 ORM 객체
user_orm = db.query(User).first()
# user_orm.id, user_orm.email 속성 접근 가능

# from_attributes=True 덕분에 dict 변환 없이 바로:
UserRead.model_validate(user_orm)  # 또는 response_model이 자동 처리
```

내부적으론 Pydantic이 모델 필드 이름으로 객체 속성을 `getattr`해 모은 뒤 검증한다. v2는 이 과정을 Rust 코어로 처리해 v1 대비 수배 빠르다고 알려져 있다(정확 수치는 Pydantic 릴리스 노트 확인 권장).

#### 【구현 디테일】

- **데이터 구조:**
  - FastAPI는 각 라우트마다 `Dependant` 트리(의존성 그래프)를 빌드해 캐시
  - Pydantic 모델은 `__pydantic_core_schema__`로 컴파일된 검증 스키마를 1회만 생성 후 재사용
- **알고리즘 복잡도:**
  - 의존성 해결: O(d) (d = 의존성 그래프 노드 수, 보통 3~10)
  - Pydantic 검증: O(n) (n = 필드 수)
- **핵심 메커니즘:**
  1. FastAPI 시작 시 `inspect.signature`로 모든 라우트 함수 시그니처 분석 → `Dependant` 캐시
  2. 요청 도착 → 캐시된 `Dependant` 그래프 순회하며 의존성 해결
  3. `yield`가 있는 의존성은 `contextlib`의 비동기 컨텍스트 매니저로 래핑됨 → 응답 후 정리 보장
  4. `response_model` 검증은 함수 반환 직후, 직렬화 직전에 한 번 실행
- **실행 흐름:** `Uvicorn ASGI → Starlette Router → FastAPI Dependant 해결 → Pydantic 입력 검증 → 핸들러 실행 → Pydantic 출력 검증 → JSON 직렬화 → 응답`

#### ⚠️ **자주 빠지는 함정**

| # | 함정 | 결과 | 회피/해결 |
|---|------|------|----------|
| 1 | **요청·응답 모델 통합** | password 같은 민감 필드 누출 | 입력은 `UserCreate`, 출력은 `UserRead`로 분리 강제. 응답엔 `response_model` 명시 |
| 2 | **`Depends(get_db)`를 `get_db()`로 호출** | 함수가 즉시 실행돼 세션 객체가 아니라 generator 반환, 라우트가 깨짐 | `Depends(get_db)` 형태 그대로 — FastAPI가 호출 책임 |
| 3 | **`response_model` 없이 ORM 객체 반환** | 직렬화 실패 또는 모든 속성 노출 | 모든 라우트에 `response_model=...` 권장. 적어도 응답 검증/필터링 보장 |
| 4 | **동기 함수에서 무거운 I/O** | FastAPI 워커가 블록돼 처리량 급감 | 동기 함수는 Starlette이 ThreadPool에서 실행하니 괜찮지만, 진짜 비동기 라이브러리(httpx, asyncpg) 쓸 거면 `async def` + `await` |
| 5 | **Pydantic v1 패턴(`orm_mode = True`)을 v2에 쓰기** | 동작 안 함 (deprecated) | v2는 `model_config = ConfigDict(from_attributes=True)` |

### ④ 🔄 대안 비교

| 비교 축 | ✅ **FastAPI** | 🔶 **Django REST Framework** | 🔶 **Flask + Marshmallow** | 🔶 **Litestar** |
|---|---|---|---|---|
| **핵심 기술** | FastAPI + Pydantic + SQLAlchemy | Django + DRF + Django ORM | Flask + Marshmallow + SQLAlchemy | Litestar + msgspec/Pydantic |
| **핵심 강점** | 타입 힌트 = 검증 + 문서, 비동기 first-class | 어드민/인증/ORM 풀스택, 매니지드 패키지 풍부 | 미니멀, 자유 구조 | FastAPI보다 더 빠름(msgspec 옵션), DI 더 강력 |
| **주요 약점** | 풀스택 매니지드 부족 (어드민 등 직접 또는 별도 패키지) | 비동기는 점진 도입 중, 코드량 많음 | 검증/문서/DI 다 직접 조립 | 생태계가 FastAPI보다 작음 |
| **적합 시나리오** | API 중심 서비스, 데이터/ML 백엔드, 자동 문서 중시 | 어드민 패널 있는 풀스택 웹, 빠른 비즈니스 앱 | 극단적 가벼움, 작은 서비스 | 고성능 + 더 정교한 DI 원할 때 |
| **타입 힌트 → 검증** | 즉시 | DRF Serializer 별도 정의 | Marshmallow 스키마 별도 정의 | 즉시 (msgspec 또는 Pydantic) |
| **자동 OpenAPI** | 기본 제공 | drf-spectacular 등 별도 | apispec 등 별도 | 기본 제공 |
| **러닝커브** | 완만~중간 (Python 타입 힌트만 알면 빠름) | 가파름 (Django 컨벤션 학습) | 완만 (단, 조각조각 직접 학습) | 중간 |
| **생태계** | 빠르게 성장 중, 매우 큼 | 매우 큼, 오래된 표준 | 매우 큼, 오래된 표준 | 신생, 빠르게 성장 |

> **종합:** "Python으로 API 중심 서비스"라면 FastAPI가 현재 가장 합리적 기본값이다. 어드민/인증/CMS 같은 풀스택 기능이 핵심이라면 Django가 여전히 강함. 극단적 가벼움이 필요하면 Flask. 더 높은 성능과 정교한 DI가 필요하면 Litestar.

### ⑤ ⭐ 선택한 기술의 우위

**핵심 강점:**

1. **타입 힌트 한 번 = 검증 + 문서 + 자동완성 + DI**
   - 설명: 일반적으로 따로 작성하는 4가지(런타임 검증, OpenAPI 문서, IDE 추론, 의존성 주입)가 한 시그니처에서 모두 파생됨.
   - 근거: 같은 엔드포인트를 Flask+Marshmallow+apispec으로 짜면 보통 3개 별도 정의가 필요. FastAPI는 1개.

2. **Pydantic v2의 Rust 코어 성능**
   - 설명: 검증 핫패스를 Rust(pydantic-core)로 옮겨 v1 대비 검증 속도가 큰 폭으로 빠르다고 알려짐.
   - 근거: 정확한 배수는 Pydantic 공식 릴리스 노트와 자체 벤치 확인 권장 (워크로드별 차이 큼).

3. **자동 OpenAPI + Swagger UI / Redoc**
   - 설명: 서비스를 띄우면 `/docs`와 `/redoc`이 즉시 동작. 프론트와의 계약을 따로 관리할 필요 줄어듦.
   - 근거: 같은 자동 문서를 다른 프레임워크에서 받으려면 추가 라이브러리와 설정 필요.

**📊 생태계 성숙도:**

| 지표 | 평가 |
|------|------|
| GitHub Stars | 매우 높음 (수만 단위, 지속 상승) |
| PyPI 다운로드 | 상위권, 빠르게 성장 (정확 수치는 PyPI Stats 확인 권장) |
| 프로덕션 검증 | Netflix, Uber, Microsoft 등 공개 사례 다수 |
| 문서 품질 | 우수 (튜토리얼이 특히 친절) |
| 한국 도입 사례 | 데이터/AI 팀 위주 빠른 확산 (스타트업 + 일부 대기업) |

### ⑥ 🔗 지식 확장과 응용

**🔄 사고 전이 — 「타입 힌트 = 실행 계약」 패턴:**

| 영역 | 응용 | 유사 사고 |
|------|------|---------|
| **Java/Kotlin** | Spring Boot의 어노테이션 기반 DI/검증 (`@Valid`, `@RequestBody`) | 같은 "선언이 곧 행동" 사고 |
| **TypeScript** | NestJS + class-validator + class-transformer | 데코레이터로 같은 효과 |
| **Rust** | Axum + serde + validator | derive 매크로로 컴파일 타임 보장 |
| **GraphQL** | Strawberry / Hasura 자동 스키마 생성 | 타입 정의 = 스키마 |
| **머신러닝** | Pydantic AI / Instructor / DSPy의 출력 스키마 강제 | LLM 출력에 같은 사고 적용 |

**📖 학습 경로:**

```
선행 지식 → [Python 3.10+ 타입 힌트, async/await, HTTP 기본]
                    ↓
          【현재 기술: FastAPI + Pydantic + SQLAlchemy】
                    ↓
          ├── 진행 방향 A: 비동기 깊이
          │     ↓
          │   [asyncpg + SQLAlchemy 2.0 async, BackgroundTasks, anyio]
          │
          ├── 진행 방향 B: 인증/보안
          │     ↓
          │   [OAuth2 PasswordBearer, JWT, Authlib, Casbin RBAC]
          │
          └── 진행 방향 C: 배포/운영
                ↓
              [Uvicorn + Gunicorn worker → Kubernetes / Fly.io / Railway]
```

**📚 추천 리소스 (우선순위 순, 한국어 자료 우선):**

| 종류 | 자료 | 설명 | 출처 |
|------|------|------|------|
| 📖 한국어 강의 | 인프런 — FastAPI로 만드는 백엔드 | 한국어 단계별 학습 | https://www.inflearn.com/ (검색) |
| 📖 한국 기술블로그 | 토스 SLASH — Python 백엔드 사례 | 실무 경험 | https://toss.tech/slash |
| 📖 한국 기술블로그 | 카카오 / 라인 / 쿠팡 ML 블로그 — FastAPI 운영 | ML 서빙 케이스 | 각 회사 기술 블로그 |
| 📖 공식 문서 | FastAPI Tutorial | 매우 친절한 단계별 공식 튜토리얼 | https://fastapi.tiangolo.com/tutorial/ |
| 📖 공식 문서 | Pydantic v2 Docs | 검증·직렬화 핵심 레퍼런스 | https://docs.pydantic.dev/latest/ |
| 📕 도서 | 《Architecture Patterns with Python》 | Cosmic Python으로 알려진 도메인/리포지토리 패턴 | Harry Percival, O'Reilly |
| 💻 오픈소스 | full-stack-fastapi-template (Tiangolo 공식) | FastAPI + PostgreSQL + React 풀스택 시작 템플릿 | https://github.com/tiangolo/full-stack-fastapi-template |
| 🎬 한국어 영상 | 노마드코더 / 인프런 — Python 백엔드 시리즈 | 한국어 인터랙티브 학습 | https://nomadcoders.co/ |
