# Few-Shot 예시 3: 아키텍처 결정 시나리오 (Enhanced Card)

> **시나리오:** CMS(콘텐츠 관리 시스템) 백엔드 DB 선택 기획 중
> **작업:** 아키텍처 결정 — PostgreSQL을 메인 DB로 선택
> **카드 종류:** Enhanced Teaching Card (결정 트리 + 리스크 매트릭스 포함)

---

## 사용자 요청

> CMS 만들 거야. 글, 사용자, 댓글, 태그 같은 핵심 엔티티가 있고 데이터 간 관계가 많아. 백엔드는 Node.js. DB 골라줘.

## AI 일반 답변

프로젝트 특성을 보면 **PostgreSQL**을 메인 DB로 추천합니다. 근거를 먼저 정리한 다음 DB 연결 계층을 만들게요.

당신의 프로젝트는 다음 특성이 명확합니다:

1. **강한 관계형 데이터 모델** — 글-댓글-사용자-태그 간 다대다/일대다 관계 다수
2. **트랜잭션 일관성 필요** — 글 발행 시 분류 카운트 업데이트 + 작업 로그 기록을 원자적으로
3. **복잡한 쿼리** — 태그 필터 + 작성자 필터 + 시간 범위 정렬 조합 쿼리
4. **상대적으로 안정된 데이터 구조** — CMS 스키마는 자주 안 바뀜

이런 시나리오에선 PostgreSQL이 업계 표준 선택입니다. 시작합니다...

## AI 실행

```bash
npm install pg @types/pg
```

`src/db/index.ts` DB 연결 모듈과 초기 스키마 설계 생성.

---

🎯 **STEP 1 — 기술 깊이 분석 (강화판)**

📌 **작업:** 아키텍처 결정 — CMS 프로젝트 영속 저장소로 PostgreSQL 선택

---

### ① 🛠️ 사용 기술

| 속성 | 내용 |
|------|------|
| **기술** | PostgreSQL 16+ |
| **분류** | 관계형 DB 관리 시스템 (RDBMS / SQL Database) |
| **역할** | 프로젝트 메인 데이터 저장 엔진. 모든 구조화 데이터의 영속화/조회/트랜잭션 관리 담당 |

**보조 기술:**
- **pg (node-postgres)** 8.11+ — Node.js의 PostgreSQL 드라이버 (저수준, 고성능)
- **ORM 옵션**: Prisma / Drizzle ORM / TypeORM (이번 단계는 우선 native pg 드라이버 사용)

### ② 💡 왜 골랐나

**프로젝트 제약:**
- **데이터 모델 제약:** 글, 사용자, 댓글, 태그 간 명확한 FK 관계 (다대다 태그-글, 일대다 사용자-댓글, 일대다 글-댓글)
- **일관성 제약:** 글 발행 시 여러 테이블(글 상태 + 분류 글수 + 활동 로그) 원자적 업데이트 필요, 부분 성공 허용 안 됨
- **쿼리 복잡도 제약:** 다중 조건 조합 필터링 (WHERE + JOIN + GROUP BY + ORDER BY + LIMIT/OFFSET)
- **데이터 규모 추정:** 초기 10만 건 미만, 중기 백만 건 가능, 단일 테이블이 억 단위 가능성 낮음
- **팀 스킬 제약:** 팀이 SQL 기초에 익숙, DB 수업 백그라운드 있음

**매칭 근거:**

| 제약 | PostgreSQL이 충족 |
|------|-------------------|
| 강한 관계형 모델 | FOREIGN KEY / REFERENCES 네이티브 지원, 캐스케이드 자동 |
| 트랜잭션 일관성 | 완전 ACID 지원, MVCC 동시성 제어, SAVEPOINT 중첩 트랜잭션 |
| 복잡 쿼리 | 강력한 쿼리 옵티마이저(비용 기반 CBO), JOIN 성능 우수, 윈도 함수/CTE 지원 |
| 데이터 규모 | 적절한 인덱스 하에 백만 건도 밀리초 응답, 단일 테이블 수십억 행 처리 가능 |
| 팀 SQL 기초 | SQL은 CS 전공 필수 과목, 학습 비용 낮음 |

**Trade-off:**
```
✅ 얻은 것:
   - 강한 일관성 보장 (ACID 트랜잭션)
   - 성숙한 관계형 모델링 (정규화 / FK)
   - 강력한 쿼리 언어 (SQL은 튜링 완전한 선언적 쿼리 언어)
   - JSONB로 유연성 보완 (순수 rigid schema 아님)
   - 30년 역사의 극단적 안정성

❌ 포기한 것:
   - MongoDB의 수평 확장 편의성 (Sharding 기본 제공)
   - MongoDB의 스키마 유연성 (필드 자유 추가/삭제, 마이그레이션 불필요)
   - MongoDB의 중첩 문서 자연 표현 (댓글을 글 문서에 직접 임베드)
   - Redis의 극단적 읽기 속도 (메모리 수준 지연)

⚖️ 이 교환이 가치 있는 이유:
   CMS의 핵심은 "구조화된 콘텐츠"라 관계형 모델이 자연 일치;
   일관성이 유연성보다 중요 (글 발행됐는데 분류 카운트 안 올라간 상황 허용 불가);
   PG의 JSONB가 미래 스키마 변경 대응 능력 유지.
```

### ③ 📚 기술 깊이 분석

#### 【핵심 원리 — PostgreSQL MVCC 멀티버전 동시성 제어】

PostgreSQL의 동시성 모델은 MySQL InnoDB와 본질적으로 다르다. MVCC 이해가 PG 이해의 열쇠다.

```
전통 락 모델 (MySQL MyISAM 등):
  쓰는 자 → 테이블 전체 락 → 읽는 자 대기 → 쓰기 완료 후 해제 → 읽기 가능
  문제: 읽기·쓰기 상호 차단, 동시성 성능 나쁨

PostgreSQL MVCC 모델:
  
  타임라인 ──────────────────────────────────────→
         T1          T2           T3          T4
  
  트랜잭션A:  [────── v1 읽기 ────] 
                              [────── v2로 업데이트 ──]
                                                  [커밋]
  
  트랜잭션B:               [────── v1 읽기 ────]     ← 스냅샷 읽음! A의 쓰기 영향 없음
                                                    ← A가 미커밋이어도 B는 차단 없음!

핵심 메커니즘:
  ┌─────────────────────────────────────────────────┐
  │ PG는 옛 데이터를 덮어쓰지 않고 새 버전을 추가          │
  │                                                   │
  │  데이터 페이지 (Heap Tuple):                       │
  │  ┌────────────────────────────────────────┐     │
  │  │ xmin=100 xmax=0   data="hello"  ← 옛 버전 │     │
  │  ├────────────────────────────────────────┤     │
  │  │ xmin=102 xmax=0   data="world"  ← 새 버전 │     │
  │  └────────────────────────────────────────┘     │
  │                                                   │
  │  각 tuple이 기록:                                  │
  │  • xmin = 이 버전을 생성한 트랜잭션 ID              │
  │  • xmax = 이 버전을 삭제/업데이트한 트랜잭션 ID(0=유효)│
  │  • visibility map으로 각 트랜잭션이 어떤 버전을 보는지 판단│
  └─────────────────────────────────────────────────┘
```

**MVCC가 가져오는 핵심 특성:**

1. **읽기는 쓰기를 차단 안 함, 쓰기도 읽기를 차단 안 함** (Reader-Writer Non-Blocking)
2. **각 트랜잭션이 일관된 시점 스냅샷을 봄** (Snapshot Isolation)
3. **대가:** dead tuples를 주기적으로 VACUUM으로 정리해 공간 회수 필요

#### 【주요 개념】

**개념 1: B-Tree 인덱스와 쿼리 옵티마이저**

```sql
-- CMS 핵심 쿼리 예시: 특정 태그의 인기순 글 목록
SELECT a.id, a.title, a.created_at, COUNT(c.id) as comment_count
FROM articles a
JOIN article_tags at ON a.id = at.article_id
JOIN tags t ON at.tag_id = t.id
LEFT JOIN comments c ON c.article_id = a.id
WHERE t.slug = 'javascript'
  AND a.status = 'published'
  AND a.created_at >= '2024-01-01'
GROUP BY a.id, a.title, a.created_at
ORDER BY comment_count DESC
LIMIT 20 OFFSET 0;
```

```sql
-- 이 쿼리를 위한 복합 인덱스 전략
-- 인덱스1: tag slug 검색 가속
CREATE INDEX idx_tags_slug ON tags(slug);

-- 인덱스2: article_tags 조인 검색 가속
CREATE INDEX idx_article_tags_article_id ON article_tags(article_id);
CREATE INDEX idx_article_tags_tag_id ON article_tags(tag_id);

-- 인덱스3: articles 필터링 + 정렬 가속 (Covering Index)
CREATE INDEX idx_articles_published_filter 
  ON articles(status, created_at DESC) 
  INCLUDE (id, title);  -- PostgreSQL 11+의 Covering Index
```

**개념 2: JSONB — 관계형 DB 안의 유연성 무기**

```sql
-- CMS의 글 "확장 속성"을 JSONB로 저장 (빈번한 ALTER TABLE 회피)
CREATE TABLE articles (
  id SERIAL PRIMARY KEY,
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  status VARCHAR(20) DEFAULT 'draft',
  author_id INTEGER REFERENCES users(id),
  metadata JSONB DEFAULT '{}',    -- 확장 필드: 커버 이미지, SEO 정보, 커스텀 설정
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 메타데이터 포함 글 삽입
INSERT INTO articles (title, content, metadata) VALUES (
  'PostgreSQL 깊이 이해',
  '...',
  '{"cover_image": "/imgs/pg-cover.jpg", "seo": {"description": "...", "keywords": ["postgres", "database"]}, "reading_time": 15}'
);

-- JSONB의 GIN 인덱스로 효율적 쿼리
CREATE INDEX idx_articles_metadata ON articles USING GIN (metadata);

-- 쿼리: 읽기 10분 이상 글 찾기
SELECT title, metadata->>'reading_time' as minutes
FROM articles
WHERE (metadata->>'reading_time')::int > 10;

-- 쿼리: 특정 SEO 키워드 포함 글 찾기
SELECT title
FROM articles
WHERE metadata @> '{"seo": {"keywords": "database"}}';
-- @> 연산자가 JSON 포함 관계 검사, GIN 인덱스로 가속
```

#### 【구현 디테일】

- **데이터 구조:**
  - **Heap File:** 데이터 페이지(8KB)에 append-only로 추가, 각 행이 Heap Tuple
  - **B-Tree Index:** 평형 다분 검색 트리, 리프 노드가 heap tuple 물리 위치 포인터(CTID) 보관
  - **Free Space Map (FSM):** 각 데이터 페이지의 빈 공간 추적, INSERT가 빠르게 위치 찾도록
  - **Visibility Map:** 모든 트랜잭션에게 보이는 페이지 표시 (VACUUM과 Index-Only Scan 가속)

- **알고리즘 복잡도:**
  - B-Tree 검색: O(log n), n = 인덱스 항목 수
  - Hash Join (등값 조인): O(N + M)
  - Sort Merge Join (범위 조인): O(N log N + M log M)
  - Nested Loop Join (작은 테이블 → 큰 테이블): O(N * M) — 최악이지만 인덱스 있으면 급감
  - VACUUM 전체 정리: O(total_tuples)

- **핵심 메커니즘:**
  1. **쿼리 옵티마이저 (Planner/Optimizer):** 통계 정보(`ANALYZE`로 수집한 히스토그램/MCV/correlation)로 각 실행 계획의 비용(Cost = CPU + I/O) 추정, 비용 최저 계획 선택
  2. **WAL (Write-Ahead Logging):** 모든 데이터 수정을 먼저 WAL 로그에 기록 후 데이터 페이지 기록, 크래시 복구 시 WAL 리플레이로 durability 보장
  3. **Checkpoint:** 주기적으로 dirty buffer를 디스크로 플러시하고 WAL 자르기, 성능과 복구 시간 균형
  4. **Autovacuum Daemon:** 백그라운드 프로세스가 dead tuples 자동 정리, 옛 트랜잭션 ID freeze, 통계 정보 업데이트

- **실행 흐름 (한 번의 SELECT):**
  ```
  Parser → Analyzer → Rewriter → Planner → Executor
                                              ↓
                                    [InitPlan] → [ExecScan]
                                                      ↓
                                            [Index Scan / Seq Scan]
                                                      ↓
                                            [Heap Fetch (필요 시)]
                                                      ↓
                                            [Result assembly]
  ```

#### ⚠️ **자주 빠지는 함정**

| # | 함정 | 결과 | 회피/해결 |
|---|------|------|----------|
| 1 | **N+1 쿼리 문제** | 루프 안에서 관련 데이터를 한 건씩 조회, O(N) DB 왕복 | JOIN 또는 `WHERE IN (...)` 일괄 쿼리. ORM은 eager loading (`include`/`populate`) |
| 2 | **인덱스 부재로 전체 스캔** | 데이터 증가 후 쿼리가 밀리초에서 초 단위로 | `EXPLAIN ANALYZE`로 실행 계획 분석. WHERE/JOIN/ORDER BY 컬럼에 인덱스 |
| 3 | **VACUUM 안 돌려서 테이블 비대화** | dead tuples가 공간 안 풀어, 테이블 부피 지속 증가, 쿼리 느려짐 | autovacuum 정상 동작 확인. 대량 DELETE 후 수동 `VACUUM ANALYZE table` |
| 4 | **장기 트랜잭션이 VACUUM 차단** | autovacuum이 해당 트랜잭션 이전 dead tuples 정리 못함, 테이블 급팽창 | `pg_stat_activity`의 장기 트랜잭션 모니터링. `idle_in_transaction_session_timeout` 설정 |
| 5 | **OID 자증 고갈 리스크 (SERIAL 타입)** | SERIAL 내부 INTEGER (최대 21억), 고쓰기 시나리오에서 고갈 가능 | 신규 프로젝트는 `BIGSERIAL` / `GENERATED ALWAYS AS IDENTITY` 일관 사용 |

### ④ 🔄 대안 비교

| 비교 축 | ✅ **선택한 방안 (PostgreSQL 16)** | 🔶 **대안 A (MongoDB 7.0)** | 🔶 **대안 B (MySQL 8.0)** | 🔶 **대안 C (SQLite)** |
|---------|--------------------------------|---------------------------|-------------------------|---------------------|
| **데이터 모델** | 관계형 (Relational / SQL) | 문서형 (Document / BSON) | 관계형 (Relational / SQL) | 관계형 (임베디드 / SQL) |
| **핵심 강점** | ACID + SQL 표준 + JSONB + 매우 강한 확장 생태계 | 스키마 유연 + 수평 확장 쉬움 + 중첩 문서 자연 | 가장 광범한 매니지드 서비스 / 클라우드 생태 | 제로 설정 / 단일 파일 배포 / 극단적 간결 |
| **주요 약점** | 수평 확장은 외부 도구 필요 (Citus/Patroni) | 약한 트랜잭션 지원 (4.0부터 다문서 트랜잭션), 진짜 JOIN 없음 | JSON 지원 PG보다 약함, 윈도 함수/CTE 지원 늦음 | 동시 쓰기 없음, 서버 측 다중 연결에 부적합 |
| **적합 시나리오** | 구조화 데이터, 강 일관성, 복잡 쿼리, GIS/전문 검색 | 빠른 프로토타입, 비구조 데이터, 애자일 반복, 대규모 수평 확장 | Web 앱 일반 선택, 클라우드 매니지드 우선, LAMP 스택 | 임베디드, 데스크톱, 개발 테스트, 저트래픽 API |
| **ACID 트랜잭션** | ✅ 완전 (MVCC Snapshot Isolation) | ⚠️ 다문서 트랜잭션 (4.0+), 격리 수준 제한 | ✅ 완전 (InnoDB MVCC) | ✅ 완전 (SERIALIZABLE) |
| **JOIN 성능** | 매우 우수 | 약함 ($lookup 메모리 제한) | 우수 | 충분 |
| **JSON 지원** | 매우 우수 (JSONB 이진, GIN 인덱스, 완전 연산자) | 매우 우수 (네이티브 문서 BSON) | 보통 (JSON 타입, GIN 인덱스 없음) | 부분 (JSON1 확장) |
| **확장성** | 풍부한 PostGIS / pg_trgm / hstore 등 | GridFS (대용량 파일) | 공식 확장 적음 | 확장 로드 방식 |
| **러닝커브** | 중간 (SQL + 관계형 모델링) | 평이 (JS 친화, JSON 직관) | 중간 (PG와 유사) | 낮음 (가장 간단한 SQL DB) |
| **역사** | 30년+ | 15년+ | 28년+ (Oracle 유지) | 20년+ (공공 영역) |

> **종합:** "구조화 콘텐츠 + 강한 관계 + 트랜잭션 요구"의 CMS 시나리오에선 PostgreSQL이 교과서적 정답이다. MongoDB의 문서 모델은 깊은 중첩 데이터에 강하지만, CMS의 글-댓글-태그 모델은 본질적으로 관계형. 무리해서 임베디드 문서로 가면 데이터 중복과 업데이트 이상(정규화 위반)이 생긴다. MySQL이 PG에 가장 근접하지만, JSON 지원/확장 생태계/쿼리 옵티마이저 성숙도에서 PG가 살짝 앞선다. SQLite는 개발/테스트 용도.

### ⑤ ⭐ 선택한 기술의 우위

**핵심 강점:**

1. **SQL + JSONB의 혼합 능력 — 두 마리 토끼**
   - 설명: PG는 순수 경직 관계형 DB가 아님. JSONB 타입으로 같은 테이블에 엄격한 구조화 컬럼(title, status, created_at)과 유연한 반구조화 컬럼(metadata)을 동시 보유 가능. CMS 핵심 필드는 타입 안전·인덱스 가속·FK 제약을 누리고, 확장 속성은 DDL 마이그레이션 없이 자유 추가/삭제.
   - 근거: PG의 JSONB 쿼리 성능이 GIN 인덱스 하에 네이티브 MongoDB의 상당 수준에 도달하면서 ACID 트랜잭션 능력 유지 (정확한 벤치 수치는 사용자 환경에서 검증 권장).

2. **업계 최강 오픈소스 쿼리 옵티마이저**
   - 설명: PG의 비용 기반 옵티마이저(CBO)는 30년+ 반복으로 Index Scan vs Seq Scan vs Bitmap Index Scan을 지능적으로 선택하고, 서브쿼리를 JOIN으로 자동 재작성, 대형 쿼리를 병렬화.
   - 근거: TPC-H 벤치마크에서 PG가 22개 복잡 쿼리 총 실행 시간이 동일 구성 MySQL보다 우월하다는 PostgreSQL 공식 Wiki 자료 (정확 수치는 공식 wiki 직접 확인 권장).

3. **비할 데 없는 확장 생태계**
   - 설명: 확장 메커니즘으로 PG가 GIS DB(PostGIS), 전문 검색 엔진(pg_trgm/tsvector), 시계열 DB(TimescaleDB), 그래프 DB(Apache Age)가 될 수 있음. CMS엔 PostGIS로 위치 기반 콘텐츠 추천, pg_trgm으로 퍼지 검색이 즉시 가능.
   - 근거: PostGIS는 업계 최선진 오픈소스 공간 DB, Google·Uber·Grab 등 프로덕션 사용 사례 알려짐.

**📊 생태계 성숙도:**

| 지표 | 평가 |
|------|------|
| GitHub Stars | 매우 높음 (수만 단위) |
| DB-Engines 순위 | 최상위권 (전 DB 종류 통틀어 상위) |
| 문서 품질 | 탁월 (튜토리얼 + 레퍼런스 + internals 매우 상세) |
| 유지보수 빈도 | 매우 활발 (매년 메이저 + 활발한 패치) |
| 프로덕션 검증 | 글로벌 톱티어 광범위 (Apple iCloud, Instagram, Shopify, Slack, Uber, Netflix 등) |
| 클라우드 매니지드 | 전 플랫폼 커버 (AWS RDS, Azure, GCP Cloud SQL, Supabase, Neon, Railway 등) |
| 커뮤니티 | 매우 빠른 응답, 메일링 리스트 + IRC + Discord + Stack Overflow 풍부 |

### ⑥ 🔗 지식 확장과 응용

**🔄 사고 전이 — 「관계형 모델 + ACID」사고의 다른 영역 응용:**

| 영역 | 응용 | 유사 사고 |
|------|------|---------|
| **분산 시스템** | 분산 트랜잭션 (2PC/Saga) | ACID 사고를 크로스 서비스로 확장 |
| **프로그래밍 언어** | 관계 대수 매핑 (LINQ / SQLAlchemy Core) | SQL 선언적 쿼리 사고를 범용 프로그래밍으로 |
| **데이터 엔지니어링** | Data Warehouse 모델링 (Star/Snowflake Schema) | 같은 정규화 사고를 분석 DB로 |
| **버전 관리** | Git 브랜치 머지 (Merge Join 비슷) | 3-way merge 알고리즘과 DB JOIN의 이론적 연결 |
| **지식 그래프** | RDF Triple Store | 관계형 모델의 또 다른 형식화 표현 |

**📖 학습 경로:**

```
선행 지식 → [관계 대수 기초, SQL (DML/DDL/DCL), DB 정규화]
                    ↓
          【현재 기술: PostgreSQL】
                    ↓
    ├── 진행 방향 A: 성능 최적화
    │     ↓
    │   [EXPLAIN ANALYZE 실행 계획 읽기 → 인덱스 설계 → 파티션 테이블 → 커넥션 풀(PgBouncer)]
    │     ↓
    │   [고동시성 튜닝: shared_buffers/work_mem/maintenance_work_mem]
    │
    ├── 진행 방향 B: 고가용성과 확장
    │     ↓
    │   [Streaming Replication → Patroni HA 클러스터 → Citus 수평 샤딩]
    │
    ├── 진행 방향 C: 현대 ORM 계층
    │     ↓
    │   [Prisma (타입 안전 ORM) / Drizzle ORM (SQL 느낌) / TypeORM (데코레이터)]
    │
    └── 진행 방향 D: PG 특화 능력
          ↓
        [PostGIS 지리 / pg_search 전문 검색 / TimescaleDB 시계열 / pgvector 벡터 유사도 (AI/RAG)]
```

**📚 추천 리소스 (우선순위 순, 한국어 자료 우선):**

| 종류 | 자료 | 설명 | 출처 |
|------|------|------|------|
| 📖 한국어 강의 | 인프런 — PostgreSQL 마스터하기 | 한국어로 SQL부터 운영까지 | https://www.inflearn.com/ (검색) |
| 📖 한국 기술블로그 | 우아한기술블로그 — PostgreSQL 실무 활용 | 백엔드 실무 케이스 | https://techblog.woowahan.com/ |
| 📖 한국 기술블로그 | 토스 SLASH 컨퍼런스 — DB 최적화 | DB 관련 한국어 강연 | https://toss.tech/slash |
| 📖 공식 문서 | PostgreSQL Documentation | 세계 최고의 오픈소스 문서 중 하나 | https://www.postgresql.org/docs/current/ |
| 📕 도서 | 《Database Internals》 Ch. 7-8 | Alex Petrov, 저장 엔진 & MVCC 심층 | O'Reilly |
| 📕 도서 | 《Designing Data-Intensive Applications》 Ch. 3 | Martin Kleppmann, LSM-Tree vs B-Tree 비교 | O'Reilly |
| 💻 인터랙티브 | PostgreSQL Tutorial | 설치부터 고급까지 완전 무료 튜토리얼 | https://www.postgresqltutorial.com/ |
| 🎬 한국어 영상 | 노마드코더 — DB 강의들 | 한국어 인터랙티브 학습 | https://nomadcoders.co/ |
| 🛠️ 도구 | pgAdmin 4 / DBeaver / TablePlus | GUI 관리, 쿼리 디버깅, EXPLAIN 시각화 | 각 공식 |

---

### ⑦ 🌳 결정 트리 (Decision Tree)

```
                        ┌──────────────────────────────┐
                        │   당신의 데이터에 관계가 있나? │
                        │ (엔티티 간 연관/참조 필요?)   │
                        └──────────────┬───────────────┘
                                       │
                    ┌──────────────────┼──────────────────┐
                    ▼                  ▼                  ▼
              【명확한 관계】     【약한 관계/중첩】    【무관계/독립 문서】
                    │                  │                  │
          ┌─────────┼─────────┐       │            ┌──────┴──────┐
          ▼         ▼         ▼       ▼            ▼             ▼
    ACID 필요?  최종 일관성  최종 일관성   MongoDB    Firebase      CouchDB
    (트랜잭션?)  허용?         OK?                  Firestore
          │         │         │
     ┌────┴────┐    │    ┌────┴────┐
     ▼         ▼    ▼    ▼         ▼
 PostgreSQL  MySQL  DynamoDB Cassandra CockroachDB
 (추천 ✅)
     
     ┌─────────────────────────────────────────────────┐
     │ 이 프로젝트의 경로:                                │
     │ 명확한 관계(글-댓글-사용자-태그) → ACID 필요(발행 트랜잭션) │
     │ → PostgreSQL ✅                                   │
     └─────────────────────────────────────────────────┘
```

**결정 경로 설명:**

1. **1층 판단 — 데이터 관계 강도:** 엔티티 간 거의 연관이 없다면(로그 수집, IoT 센서 등) 문서형이나 키-값 DB가 자연스러움. CMS의 글-댓글-사용자-태그는 다수 FK 관계 → 왼쪽 분기.

2. **2층 판단 — 일관성 요구:** 잠깐의 불일치 허용 가능(소셜 좋아요 수 등)이면 NoSQL 가능. CMS "글 발행"은 다중 테이블 원자 업데이트 필요 → 강 일관성 분기 → PostgreSQL.

3. **특수 케이스 — 억 단위 + 수평 확장 필수:** Citus(PG 샤딩 확장) 또는 Cassandra/DynamoDB로 (일관성 타협 + 확장성).

### ⑧ ⚠️ 리스크와 완화책

| 리스크 종류 | 구체 리스크 | 가능성 | 영향도 | 완화책 |
|---------|---------|--------|---------|---------|
| **운영 리스크** | Autovacuum 설정 부적절로 테이블 비대화, 디스크 초과 사용 | 중 | 중 | `pg_stat_user_tables`의 `dead_tuple_count` 모니터링. 적절한 `autovacuum_vacuum_scale_factor` 설정. 프로덕션 알람 |
| **성능 리스크** | 데이터 증가로 복잡 JOIN 쿼리가 느려지고, 적절한 인덱스 없을 시 전체 스캔 | 중 | 상 | SQL 리뷰 규약: 모든 운영 쿼리 `EXPLAIN ANALYZE` 통과. 슬로우 쿼리 로그(`log_min_duration_statement = 1000`) 정기 리뷰 |
| **확장 리스크** | 단일 PG가 성능 한계(CPU/IO/연결 수) 도달 후 수직 확장 비용 지수 증가 | 낮음(중기) | 상 | 초기: PgBouncer로 연결 오버헤드 감소. 중기: 읽기/쓰기 분리(Streaming Replication Standby 읽기 전용). 장기: Citus 샤딩 또는 매니지드 클라우드로 (Supabase/RDS) |
| **스키마 변경 리스크** | CMS 기능 반복에 잦은 ALTER TABLE 필요, 대형 테이블 DDL이 락 발생 | 중 | 중 | `ALTER TABLE ... ADD COLUMN ... IF NOT EXISTS` 비차단 문법. 대형 테이블은 `pg_repack`로 온라인 재구축. 유연 필드는 JSONB 우선 |
| **팀 스킬 리스크** | 팀 SQL 능력 부족으로 비효율 쿼리(N+1 / 인덱스 부재 / 전체 스캔) 생산 | 중 | 상 | Code Review에서 SQL 필수 검토. ORM 계층(Prisma/Drizzle)으로 직접 SQL 빈도 낮춤. 자주 쓰는 쿼리 템플릿 라이브러리 |
| **백업 리스크** | 자동 백업 설정 누락으로 데이터 손실 복구 불가 | 낮음 | 매우 높음 | 첫날부터 `pg_dump` 정기 스케줄 + WAL 아카이브 + Point-in-Time Recovery(PITR). `pgbackrest` 또는 클라우드 백업 활용 |
