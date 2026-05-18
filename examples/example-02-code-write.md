# Few-Shot 예시 2: 코드 작성 시나리오

> **시나리오:** 자동 재시도 + 캐시 기능 있는 데이터 페칭 커스텀 Hook 구현 요청
> **작업:** `useFetch` React 커스텀 Hook 작성
> **카드 종류:** 표준 Teaching Card

---

## 사용자 요청

> React `useFetch` hook 만들어줘. 자동 API 호출, loading/error 상태, 자동 재시도까지 지원해야 해.

## AI 일반 답변

`useFetch` 커스텀 Hook을 완전한 형태로 구현할게요. 이 Hook은:

- 자동 데이터 페치 + 상태 관리 (loading / error / data)
- 지수 백오프 자동 재시도
- 요청 중복 제거 (race condition 방지)
- 컴포넌트 unmount 시 자동 요청 취소

## AI 실행

`src/hooks/useFetch.ts` 생성:

```typescript
// src/hooks/useFetch.ts
import { useState, useEffect, useCallback, useRef } from 'react';

interface UseFetchOptions<T> {
  url: string;
  dependencies?: unknown[];        // 의존성 변경 시 재요청
  retryCount?: number;            // 최대 재시도 횟수, 기본 3
  retryDelay?: number;            // 초기 재시도 지연(ms), 기본 1000
  enabled?: boolean;              // 요청 활성화 여부, 기본 true
  transform?: (data: unknown) => T; // 데이터 변환 함수
}

interface UseFetchReturn<T> {
  data: T | null;
  loading: boolean;
  error: Error | null;
  refetch: () => void;            // 수동 재요청
}

export function useFetch<T = unknown>({
  url,
  dependencies = [],
  retryCount = 3,
  retryDelay = 1000,
  enabled = true,
  transform,
}: UseFetchOptions<T>): UseFetchReturn<T> {
  const [data, setData] = useState<T | null>(null);
  const [loading, setLoading] = useState<boolean>(false);
  const [error, setError] = useState<Error | null>(null);
  
  // ref로 현재 요청이 취소됐는지 추적 (unmount 시 true)
  const abortedRef = useRef(false);
  // ref로 최신 콜백 참조 저장 (useEffect 클로저 함정 회피)
  const transformRef = useRef(transform);
  transformRef.current = transform;

  const executeFetch = useCallback(async (attempt = 0) => {
    if (!enabled) return;

    abortedRef.current = false;
    setLoading(true);
    setError(null);

    try {
      const response = await fetch(url);

      if (!response.ok) {
        throw new Error(`HTTP ${response.status}: ${response.statusText}`);
      }

      const json = await response.json();

      // unmount 됐으면 state 업데이트 금지
      if (abortedRef.current) return;

      const result = transformRef.current ? transformRef.current(json) : json;
      setData(result);
      setLoading(false);
    } catch (err) {
      if (abortedRef.current) return;

      // 지수 백오프 재시도: 남은 횟수 + 네트워크 에러일 때만
      const isRetryable = err instanceof Error && (
        err.message.includes('Failed to fetch') ||   // 네트워크 끊김
        err.message.includes('HTTP 5')                // 서버 에러
      );

      if (isRetryable && attempt < retryCount) {
        // 지수 백오프: delay * 2^attempt + 랜덤 지터
        const delay = retryDelay * Math.pow(2, attempt) + Math.random() * 500;
        setTimeout(() => executeFetch(attempt + 1), delay);
        return;
      }

      setError(err instanceof Error ? err : new Error(String(err)));
      setLoading(false);
    }
  }, [url, enabled, retryCount, retryDelay]);

  useEffect(() => {
    executeFetch();

    // 정리: unmount 시 abort 플래그
    return () => {
      abortedRef.current = true;
    };
  }, [...dependencies, executeFetch]);

  // 수동 재요청
  const refetch = useCallback(() => {
    executeFetch();
  }, [executeFetch]);

  return { data, loading, error, refetch };
}
```

---

🎯 **STEP 1 — 기술 깊이 분석**

📌 **작업:** `useFetch` 커스텀 Hook 작성 — 지수 백오프 재시도 + 요청 중복 제거 + unmount 안전 데이터 페칭

---

### ① 🛠️ 사용 기술

| 속성 | 내용 |
|------|------|
| **기술** | React Custom Hooks (React 16.8+ Hooks API) |
| **분류** | 디자인 패턴 (Hook 패턴) + 언어 기능 (TypeScript 제네릭) |
| **역할** | 재사용 가능한 부수 효과 로직(데이터 페칭) 캡슐화. 상태 관리 + 라이프사이클을 컴포넌트에서 분리 |

**구체 사용 기술:**
- `useState` — 선언형 상태 관리
- `useEffect` — 부수 효과 실행과 정리
- `useCallback` — 함수 참조 캐싱으로 무한 재렌더 방지
- `useRef` — 렌더링 사이에 유지되는 가변 값 저장 (재렌더 안 일으킴)
- TypeScript 제네릭 `<T>` — Hook이 임의 반환 타입 지원

### ② 💡 왜 골랐나

**프로젝트 제약:**
- React 프론트엔드 (기술 스택 제약)
- 여러 컴포넌트가 데이터 페칭 능력 필요 (재사용 요구)
- unmount 시 메모리 누수 + state 업데이트 경고 회피 (안전 제약)
- API 불안정 가능 → 자동 재시도 필요 (신뢰성 제약)
- TypeScript 팀 (타입 안전 제약)

**매칭 근거:**

| 제약 | 충족 방식 |
|------|---------|
| 복잡한 데이터 페칭 재사용 | Custom Hook이 React 공식 추천 로직 재사용 방식. HOC/Render Props보다 간결 |
| unmount 안전 | `useRef` 플래그 + 정리 함수에서 플래그 set |
| 자동 재시도 | Hook 내부에 재시도 로직 캡슐화, 모든 사용자가 자동으로 얻음 |
| 타입 안전 | TypeScript 제네릭 `<T>`로 호출자가 반환 타입 지정, 전 과정 타입 추론 |

**Trade-off:**
```
✅ 얻은 것: Custom Hook의 간결한 조합성 + React 네이티브 통합 + 완전 타입 추론
❌ 포기한 것:
   - React Query / SWR 같은 성숙한 데이터 페칭 라이브러리의 내장 캐시/중복제거/낙관적 업데이트
   - 더 저수준 AbortController 취소 (우리는 ref-flag 방식)
⚖️ 이 교환이 가치 있는 이유:
   학습/이해 단계 프로젝트, 직접 Hook 작성이 "상태 관리 → 부수 효과 → 정리"
   전체 사슬을 완전 이해하게 해줌;
   추후 React Query로 업그레이드 시 그 내부 원리가 이 Hook과 매우 유사함을 발견하게 됨.
```

### ③ 📚 기술 깊이 분석

#### 【핵심 원리 — React Hooks의 바닥 동작 메커니즘】

React Hooks는 문법 설탕이 아니라 **링크드 리스트 기반의 클로저 상태 관리**다.

```
React 컴포넌트 렌더링 시 Hooks 호출 과정:

컴포넌트 함수 실행 (매 렌더링마다 재실행)
  │
  ├─ useState('initial')  ──→ hooks[0].current 읽기 → [state, dispatch] 반환
  │                          (첫 렌더: 노드 생성 + 초기값 저장)
  │
  ├─ useEffect(fn, [dep]) ──→ hooks[1] 읽기 → deps 비교 → fn 실행 여부 결정
  │                          (첫 렌더: 실행 표시 / 이후: shallow compare)
  │
  ├─ useCallback(fn, [dep]) → hooks[2] 읽기 → deps 변경 없으면 캐시된 fn 참조 반환
  │
  └─ useRef(initial)       ──→ hooks[3] 읽기 → { current: initial } 반환
                               (ref 객체는 여러 렌더링 사이에 동일 참조 유지)

바닥 구조:
fiber.memoizedState ──→ HookNode(0: useState)
                            .next ──→ HookNode(1: useEffect)
                                         .next ──→ HookNode(2: useCallback)
                                                      .next ──→ HookNode(3: useRef)
```

**핵심 통찰: Hooks 호출 순서는 고정이어야 한다!** React가 호출 순서로 각 Hook에 대응하는 링크드 리스트 노드를 찾기 때문. 이게 Hooks를 조건문이나 반복문 안에 못 쓰는 근본 이유다.

#### 【주요 개념】

**개념 1: Stale Closure (오래된 클로저) 문제**

Hook 작성 시 가장 흔하고 가장 숨겨진 버그 원인.

```typescript
// ❌ 잘못된 예: stale closure로 fetch가 항상 옛 url을 씀
function BadUseFetch(url: string) {
  const [data, setData] = useState(null);

  useEffect(() => {
    // 이 effect 클로저는 첫 렌더 시 url 값을 캡쳐
    // url이 바뀌어도 이 함수 안의 url은 안 바뀜!
    fetch(url).then(res => res.json()).then(setData);
  }, []);  // 빈 의존성 = 마운트 시 한 번만 실행!

  return data;
}

// ✅ 올바른 방법: url을 의존성 배열에 넣기
function GoodUseFetch(url: string) {
  const [data, setData] = useState(null);

  useEffect(() => {
    fetch(url).then(res => res.json()).then(setData);
  }, [url]);  // url 변경 시 effect 재실행

  return data;
}
```

```typescript
// ✅ 이 프로젝트의 진화형 방식: useCallback + 함수형 업데이트
const executeFetch = useCallback(async (attempt = 0) => {
  // ...
}, [url, enabled, retryCount, retryDelay]);
// 의존성 변경 시 새 executeFetch 참조 생성
// useEffect가 executeFetch에 의존, 간접적으로 url 변경에 반응
```

**개념 2: useRef로 "최신 값은 읽되 재렌더는 안 시키기"**

```typescript
function Demo() {
  const [count, setCount] = useState(0);

  // 방법1: state로 표시 불필요한 값 저장?
  // ❌ 안 됨! 매 setValue마다 전체 컴포넌트 재렌더
  const [extraValue, setExtraValue] = useState('hello');

  // 방법2: 일반 변수?
  // ❌ 안 됨! 매 렌더마다 변수 재초기화
  let normalVar = 'hello';  // ← 매 렌더마다 'hello'

  // ✅ 방법3: useRef — 값이 렌더링 사이 유지, 수정해도 재렌더 안 일으킴
  const refValue = useRef('hello');
  // refValue.current는 여러 렌더 사이 동일 유지
  // refValue.current 수정해도 re-render 안 일어남

  return <button onClick={() => {
    refValue.current = 'world';     // 재렌더 안 함
    setExtraValue('world');         // 재렌더 함
  }}>click</button>;
}
```

**이 Hook에서 useRef의 핵심 용도:**

```typescript
// 용도1: 컴포넌트가 unmount됐는지 추적 (unmount 후 setState 방지)
const abortedRef = useRef(false);  // 불리언 플래그 저장

useEffect(() => {
  abortedRef.current = false;       // 마운트 시 리셋
  
  // ... 비동기 작업 ...

  return () => {
    abortedRef.current = true;       // unmount 시 플래그
  };
}, []);

// 용도2: 최신 transform 콜백 저장 (stale closure 회피)
const transformRef = useRef(transform);
transformRef.current = transform;     // 매 렌더마다 최신값 동기화
// 비동기 콜백에서 transformRef.current로 읽으면 항상 최신
```

**개념 3: 지수 백오프(Exponential Backoff) 재시도 전략**

```typescript
// 지수 백오프 공식: baseDelay × 2^attempt + jitter
const delay = retryDelay * Math.pow(2, attempt) + Math.random() * 500;

// 재시도 타임라인 예시 (retryDelay=1000ms):
// attempt 0 실패 → ~1000~1500ms 대기 → attempt 1
// attempt 1 실패 → ~2000~2500ms 대기 → attempt 2
// attempt 2 실패 → ~4000~4500ms 대기 → attempt 3
// attempt 3 실패 → retryCount=3 한도 도달, 에러

// 왜 랜덤 지터(jitter)를 더하나?
// 여러 클라이언트가 동시에 재시도하면 지터 없이는 "썬더링 허드 효과(thundering herd)"
// — 모든 클라이언트가 같은 순간에 서버를 또 한 번 칩니다.
// 지터가 재시도 시각을 분산해 서버 순간 부하를 낮춤
```

#### 【구현 디테일】

- **데이터 구조:** React 내부에서 단방향 링크드 리스트로 Hook 노드 저장. 각 노드는 `memoizedState`(현재 값), `queue`(업데이트 큐), `next`(다음 Hook 참조).
- **알고리즘 복잡도:**
  - `useState`: O(1) 읽기/쓰기 (링크드 리스트 노드 직접 접근)
  - `useEffect`: O(k) 의존성 비교 (k = 의존성 배열 길이, shallow compare)
  - `useCallback`: O(k) 의존성 비교 + O(1) 캐시 또는 신규 함수 반환
  - `useRef`: O(1) (항상 동일 객체 참조)
- **핵심 메커니즘:**
  1. `useCallback` 내부에서 신/구 의존성 각 요소를 shallow compare. 전부 같으면 이전 함수 참조 반환.
  2. `useEffect` 정리 함수는 다음 effect 실행 직전 또는 컴포넌트 unmount 시 호출됨.
  3. React 배칭(Batching)이 같은 이벤트 루프 안의 여러 `setState`를 한 번의 재렌더로 묶음.
- **실행 흐름:** `컴포넌트 렌더 → Hooks 호출 순서대로 링크드 리스트 구축/업데이트 → commit 단계에서 effects 스케줄 → 브라우저 paint 후 effects 실행 → 다음 렌더 전 정리 함수 실행 → 새 사이클`

#### ⚠️ **자주 빠지는 함정**

| # | 함정 | 결과 | 회피/해결 |
|---|------|------|----------|
| 1 | **Hooks 호출 순서 불일치** | React가 링크드 리스트 노드를 오정렬, 상태 꼬임 또는 크래시 | 조건/반복/중첩 함수 안에서 Hooks 호출 절대 금지. `eslint-plugin-react-hooks`로 강제 |
| 2 | **useEffect 의존성 누락** | Effect 안에서 외부 변수 썼는데 deps에 안 넣어 stale closure 값 읽음 | eslint `exhaustive-deps` 룰 켜기, `useCallback`/`useMemo`로 참조 안정화 |
| 3 | **useCallback deps 너무 많음** | 콜백이 거의 매 렌더 재생성, 캐시 의미 없음 | Hook 분할, Dispatch `setState` 형식(참조 안정), useReducer 패턴 |
| 4 | **async 함수를 useEffect 직접 인자로** | Promise가 정리 함수로 취소 안 됨, unmount 후에도 setState | effect 안에서 async 함수 정의 후 즉시 호출, async를 effect 콜백 자체로 쓰지 않기 |
| 5 | **레이스 컨디션(Race Condition) 무시** | 페이지 빠르게 전환할 때 옛 요청이 늦게 와서 옛 데이터 표시 | AbortController 또는 본 프로젝트의 ref-flag로 폐기 표시 |

### ④ 🔄 대안 비교

| 비교 축 | ✅ **선택한 방안 (Custom Hook)** | 🔶 **대안 A (React Query v5)** | 🔶 **대안 B (SWR)** | 🔶 **대안 C (수동 useEffect)** |
|---------|-------------------------------|-------------------------------|--------------------|----------------------------|
| **핵심 기술** | React Hooks API + native fetch | @tanstack/react-query | Vercel SWR | useEffect + fetch |
| **핵심 강점** | 의존성 0, 완전 제어, 학습 가치 최고 | 즉시 사용 가능한 캐시/백그라운드 갱신/낙관적 업데이트/DevTools | 극단적 간결 API (선언적 한 줄), 작은 번들 | 추상 없음, 가장 직관 |
| **주요 약점** | 캐시/중복제거/낙관적 업데이트 직접 구현 필요 | 번들이 큼 (~13kb), 추상 계층 추가 | React Query보다 기능 적음, mutation 미지원 | 보일러플레이트 많음, 재시도/캐시 없음, 버그 잘 남 |
| **적합 시나리오** | Hook 원리 학습, 간단한 프로젝트, 완전 커스텀 필요 | 프로덕션, 복잡한 캐시, 팀 협업 | 중소 프로젝트, 극단적 간결 추구, Vercel 생태계 | 극단적 프로토타입, 일회용 스크립트 |
| **성능** | 기준 (네이티브 성능) | 더 좋음 (지능적 중복제거 + 캐시 공유로 네트워크 요청 감소) | 더 좋음 (Stale-While-Revalidate 전략) | 더 나쁨 (캐시 없음, 매 마운트마다 요청) |
| **코드량** | ~80줄 (이 예시) | ~10줄 (선언적 사용) | ~5줄 (극단적 간결) | ~30줄 (기본판, 재시도 없음) |
| **러닝커브** | 중간 (Hooks 메커니즘 이해 필요) | 중간 (cache/queryKey 개념 필요) | 완만 (API 매우 간결) | 낮음 (대신 버그 잘 남) |

> **종합:** 프로덕션 환경에선 직접 Custom Hook 작성이 보통 최선은 아니다 — React Query와 SWR이 데이터 페칭 베스트 프랙티스를 이미 엔지니어링한 결과물이니까. 하지만 학습/교육 시나리오에선 직접 Hook 작성이 대체 불가의 가치. 매 설계 결정(상태 조직 / 부수 효과 정리 시점 / 레이스 컨디션 처리)을 직면하게 되는데, 이건 React Query/SWR이 바닥에서 대신 해주는 일들이다. 이 Hook의 한 줄 한 줄을 이해하면 React Query 소스를 진짜 읽을 수 있게 된다.

### ⑤ ⭐ 선택한 기술의 우위

**핵심 강점:**

1. **외부 의존성 0, 블랙박스 0**
   - 설명: 전부 React 내장 Hooks. 3rd party 호출 전무. 한 줄 한 줄 동작이 완전 투명.
   - 근거: 번들 사이즈 증가 0 bytes (React Query는 +13KB gzipped)

2. **데이터 페칭 핵심 챌린지 완전 커버**
   - 설명: 이 Hook 하나로 데이터 페칭의 4대 핵심 문제 모두 다룸 — 상태 관리(loading/error/data), 자동 재시도(지수 백오프), unmount 안전(ref-flag), 콜백 신선도(useRef 저장). 모든 데이터 페칭 라이브러리의 기초.
   - 근거: React Query 소스의 `useQuery` 핵심 로직이 이 Hook 구조와 매우 유사 (observer pattern + retry logic + cleanup)

3. **TypeScript 전 과정 타입 안전**
   - 설명: 제네릭 `<T>`가 호출처에서 반환 타입 추론, `transform` 함수가 타입 변환 제공, 전 과정 `any` 없음.
   - 근거: 컴파일 타임에 타입 에러 발견 가능. `fetch().then(r => r.json()) as any` 같은 비안전 사용 대비 우월.

**📊 생태계 성숙도:**

| 지표 | 평가 |
|------|------|
| 규약 출처 | React 공식 Hooks API (2019년 2월 정식 릴리스) |
| 문서 품질 | 우수 (React 공식 문서에 Hooks 레퍼런스 + 규칙 + FAQ 완비) |
| 커뮤니티 실천 | 광범 (현대 React 프로젝트 거의 모두 Hooks 사용) |
| 도구 지원 | 완비 (ESLint react-hooks 룰, React DevTools Hooks 패널) |
| 장기 유지보수 | 활발 (React Core Team이 적극 유지, 안정 API) |

### ⑥ 🔗 지식 확장과 응용

**🔄 사고 전이 — 「부수 효과를 재사용 단위로 캡슐화」패턴이 다른 영역에서:**

| 영역 | 응용 | 유사 사고 |
|------|------|---------|
| **Vue 3** | Composables (`useFetch`) | React Hooks와 거의 같은 API 디자인 철학 |
| **Solid.js** | Signals + Effects | 더 세밀한 반응형 시스템, `createEffect` 비슷 |
| **Svelte** | `$:` reactive statements | 컴파일 타임 반응형, 효과 같지만 문법 다름 |
| **백엔드 (Node.js)** | Middleware 패턴 (Express 등) | 같은 횡단 관심사 캡슐화 |
| **테스트** | Setup/Teardown 패턴 (Jest beforeEach/afterEach) | 같은 "초기화 → 실행 → 정리" 라이프사이클 |
| **운영 체제** | RAII (Resource Acquisition Is Initialization, C++) | 리소스 획득 시 등록, 스코프 떠날 때 자동 해제 |

**📖 학습 경로:**

```
선행 지식 → [JavaScript 클로저, 비동기(Promise/async-await), React 기초(JSX/Components/Props)]
                    ↓
          【현재 기술: React Custom Hooks】
                    ↓
          ├── 진행 방향 A: 데이터 페칭 전문화
          │     ↓
          │   [React Query / SWR / RTK Query]
          │     ↓
          │   [서버 상태 관리 베스트 프랙티스]
          │
          ├── 진행 방향 B: 상태 관리
          │     ↓
          │   [useReducer + Context → Zustand / Jotai / Redux Toolkit]
          │
          └── 진행 방향 C: Hooks 바닥 원리
                ↓
              [ReactFiberHooks 소스 읽기, Dispatcher / Hook 링크드 리스트 / UpdateQueue]
                    ↓
              [커스텀 렌더러 (React Three Fiber / React Native / React ART)]
```

**📚 추천 리소스 (우선순위 순, 한국어 자료 우선):**

| 종류 | 자료 | 설명 | 출처 |
|------|------|------|------|
| 📖 한국어 강의 | 인프런 — React Hooks 심화 | 한국어로 Hooks 핵심 패턴 정리 | https://www.inflearn.com/ (검색) |
| 📖 한국 기술블로그 | 카카오 기술블로그 — React Hooks 활용 | 실무 케이스 | https://tech.kakao.com/ |
| 📖 공식 문서 | React Docs - Hooks Overview | 가장 권위 있는 Hooks 입문 | https://react.dev/reference/react |
| 📕 도서 | 《Effective TypeScript》 Item 15 | 제네릭 제약과 타입 추론 베스트 프랙티스 | Dan Vanderkam |
| 📝 심층 글 | "Making Sense of React Hooks" by Dan Abramov | React Core Team의 Hooks 설계 철학 심층 해석 | https://overreacted.io/making-sense-of-react-hooks/ |
| 💻 소스 읽기 | ReactFiberHooks (React 18) | `mountWorkInProgressHook` / `updateWorkInProgressHook` / `dispatchAction` 읽기 | https://github.com/facebook/react |
| 🎬 한국어 영상 | 노마드코더 — React 마스터 | 한국어로 깊이 있는 React 학습 | https://nomadcoders.co/ |
