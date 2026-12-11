# JUBU (주부) - Product & Architecture Specification

## 1. Executive Summary
- **Service Name:** JUBU (주부)
- **Core Value Proposition:** 미국 등 해외 거주자를 위한 직관적인 반찬/식단 고민 해결 및 로컬 식재료 기반 다문화 레시피 공유 & 개인 요리 다이어리 플랫폼
- **Target Audience:**
  - '오늘 무슨 반찬 해먹지?'를 매일 고민하는 1인 가구, 유학생, 다문화 가정
  - 자기가 만든 요리와 레시피, 실전 팁을 인스타그램처럼 기록하고 관리하려는 사용자
  - 한국 식재료를 현지 미국 마트(Trader Joe's, Stop & Shop 등)에서 대체해 요리하려는 사용자
  - 계량단위(Metric vs. Imperial) 차이로 요리에 어려움을 겪는 사용자

---

## 2. Core Functional Pillars

### A. User Profile & Unit Preference Engine
- **온보딩 가입 설정:** 가입 시 선호 도량형(Metric: g, ml vs. Imperial: oz, cups) 및 주식/선호 식단(Cuisines) 선택.
- **자동 단위 렌더링:** 상세 화면에서 매번 번거롭게 토글할 필요 없이, 유저 프로필 설정에 맞춰 UnitConverter가 모든 재료를 선호 단위로 자동 변환하여 출력.

### B. Personal Cook Log & Diary (인스타형 다이어리)
- **My Log (내 요리 일지):** 내가 직접 요리하고 기록한 레시피들을 캘린더/그리드 피드 형태로 아카이빙.
- **실전 요리 평가 메저 (Cook Measures):**
  - 요리 만족도/완성도 (Satisfaction Score, 5점 만점)
  - 작성자 실전 메모 (Cook Note: '간장을 반 스푼 줄일 것', '중불에서 2분 더 굽기' 등)
  - 독자가 별점 매길 수 있는 시스템 0개부터 0.5개씩 5개까지
  
### C. Recipe Creator & Swaps Input
- 단계별 조리법, 타이머 시간, 재료 수치 및 미국 현지 대체재(substitutions), 마트 코너 팁(storeTip) 등록 폼.

### D. Local Ingredient Swaps
- 현지 마트 대체재 정보 첨부 (예: 고춧가루 -> 카이엔 페퍼 + 파프리카 가루 / Trader Joe's Spice aisle).

### E. Hands-Free Cooking Mode
- 싱크대 거치 상태에서 멀리서도 잘 보이는 대형 폰트 UI, 스크롤 없는 단계별 페이지뷰(PageView) 슬라이드, 조리 시간 내장 타이머.

### F. Gamification & Title System (업적/칭호)
- 활동 기반 칭호 해금 (예: 'K-반찬 장인', '트레이더 조 개척자', '퓨전 연금술사') 및 대표 칭호 장착.

---

## 3. UI/UX Layout Architecture
- **Onboarding / Sign-Up Flow:**
  - Google Sign-In -> 기본 단위 선택 (Metric vs Imperial)
  - 선호 요리/식단 선택 (Korean, Fusion, Western, Quick Meal 등)
- **Main Feed (Triple Tab View):**
  - [Explore] (2열 그리드): 오늘 뭐 먹지? 비주얼 탐색
  - [Friends] (1열 카드): 팔로우한 친구들의 최신 요리 및 소셜 피드
  - [My Log] (인스타 프로필형 그리드): 내가 올린 요리 다이어리 & 통계
  - Floating Action Button: [+] 새 레시피 / 오늘 요리 기록 추가
- **Recipe Detail Screen:**
  - 유저 기본 단위 자동 변환 렌더링
  - 완성도(별점), 추천 태그, 실전 메모 카드
  - [요리 모드 시작] 버튼
- **Create Recipe / Cook Log Screen:**
  - 기본 정보, 재료 및 대체재 등록
  - 완성도 별점, 추천 태그, 실전 후기 메모 작성
- **Cooking Mode Screen:**
  - 풀스크린 대형 폰트 & 타이머

---

## 4. Technical Architecture
- **Framework:** Flutter (Android, iOS, Web)
- **Language:** Dart
- **State Management:** Provider
- **Backend:** Firebase (jubu-9d725)
- **Architecture Pattern:** Feature-First

### Directory Structure
```text
lib/
├── core/
│   ├── constants/
│   ├── utils/
│   └── widgets/
├── features/
│   ├── auth/
│   ├── recipe/
│   ├── cooking_mode/
│   └── remix/
├── firebase_options.dart
└── main.dart
```

---

## 5. Domain Data Models (Dart)

### A. User Model (온보딩 및 단위 설정 반영)
```dart
class UserModel {
  final String uid;
  final String displayName;
  final String email;
  final String photoUrl;
  final bool preferImperial;
  final List<String> preferredCuisines;
  final String? equippedTitle;
  final List<String> unlockedTitles;
  final List<String> followingUids;

  UserModel({
    required this.uid;
    required this.displayName;
    required this.email;
    required this.photoUrl;
    this.preferImperial = false;
    this.preferredCuisines = const ['Korean'];
    this.equippedTitle;
    this.unlockedTitles = const [];
    this.followingUids = const [];
  });
}
```

### B. Recipe Model (요리 다이어리 & 평가 필드 반영)
```dart
class Ingredient {
  final String name;
  final double amount;
  final String unit;
  final List<String> substitutions;
  final String? storeTip;

  Ingredient({
    required this.name;
    required this.amount;
    required this.unit;
    this.substitutions = const [];
    this.storeTip;
  });
}

class RecipeStep {
  final int stepNumber;
  final String instruction;
  final int? timerMinutes;

  RecipeStep({
    required this.stepNumber;
    required this.instruction;
    this.timerMinutes;
  });
}

class RecipeModel {
  final String id;
  final String title;
  final String description;
  final String authorId;
  final String authorName;
  final String? authorTitle;
  final String imageUrl;
  final String category;
  final int cookingTimeMinutes;
  final List<Ingredient> ingredients;
  final List<RecipeStep> steps;
  final double satisfactionScore;
  final String recommendationTag;
  final String? cookNote;
  final String? parentRecipeId;
  final int remixCount;
  final DateTime createdAt;

  RecipeModel({
    required this.id;
    required this.title;
    required this.description;
    required this.authorId;
    required this.authorName;
    this.authorTitle;
    required this.imageUrl;
    required this.category;
    required this.cookingTimeMinutes;
    required this.ingredients;
    required this.steps;
    this.satisfactionScore = 5.0;
    this.recommendationTag = '친구들에게 추천!';
    this.cookNote;
    this.parentRecipeId;
    this.remixCount = 0;
    required this.createdAt;
  });
}
```

---

## 6. Implementation Roadmap

> **문서 역할:** 일상 구현 기록은 `CHANGELOG.md` / 사용법은 `PROJECT_MANUAL.md`가 최신이다.  
> 이 SPEC은 제품·아키텍처 기준선이며, 아래 §6–§8을 기준으로 앞으로 맞춘다. (위 §3–§5 일부 예시는 초안이라 코드와 다를 수 있음 — 코드·MANUAL 우선.)

### Done (요약, 2026-12 기준)
- 하단 4탭: Friends(홈) / Explore / Messages / My Log + FAB 작성
- Firebase Auth·Firestore·Storage·FCM(옵트인) / 팔로우 / 채팅 / 인앱·digest 알림
- 레시피 CRUD, Cook your version(포크는 기본 비공개), Private/Public, 별점 큐, Cooking Mode, 칭호 해금 + **휠 피커 장착**
- Prep/Cook time, Difficulty, dietaryFlags 자동 감지 + Explore 필터 + 면책 가이드

### Phases (원래 계획)
- **Phase 1–3:** UI·Firebase·소셜/칭호 — 대부분 완료
- **Phase 4:** 계보(Cook your version)는 있음. Remix 원탭은 제거됨. 배포·품질·추천 고도화 남음

---

## 7. Future — Recommendation algorithms (반드시 구현)

지금 홈/검색의 “추천”은 **자리만 잡은 placeholder**다. 제품 차별화 전에 아래를 본 구현으로 교체해야 한다. 까먹지 말 것.

### 7.1 Home (Friends 탭) 레시피 추천
- **현재:** `lib/features/recipe/services/recipe_recommend.dart` — 취향에 맞는 글은 앞, Nut-free·Seafood-free처럼 피하는 글은 뒤. 그룹 안 순서는 그대로. 점수 랭킹은 아직 없음.
- **앞으로 구현할 것:**
  - 유저 취향(선호 요리, 조리 시간/난이도, dietary, 과거 조회·요리·별점) 기반 스코어링
  - 팔로우한 사람 최신 글 vs “발견용 추천” 분리 정책 명확화
  - Cold start / 데이터 부족 시 안전한 폴백
  - (가능하면) 서버 또는 Cloud Function에서 배치·실시간 점수 — 클라이언트만의 임시 정렬을 넘기기

### 7.2 Explore 검색 키워드(칩) 추천
- **현재:** `ExploreDietarySuggestions.forUser` — dietary 칩 고정 목록(취향 훅만 연결).
- **앞으로 구현할 것:**
  - 유저 취향·최근 검색·자주 쓰는 태그·dietary 선호에 따라 **추천 키워드가 바뀌는** 알고리즘
  - 인기/시즌/로컬 트렌드 키워드와 개인화 혼합
  - 칩 = “추천 키워드”이지 전체 카탈로그 고정 UI가 아님 (이미 그렇게 설계해 둠)

---

## 8. Next backlog (우선 후보)

1. **§7 추천 알고리즘** (홈 랭킹 + Explore 키워드) — 본체 보류. 믹스 골격만 있음
2. ~~**Block / Report**~~ — blockedUids + reports, 프로필/상세 ⋯ 메뉴, Settings 차단 목록
3. ~~**Friends 팔로잉+추천 믹스**~~ — buildFriendsHomeFeed (~3+3, 셔플, pull-to-refresh 재섞기)
4. ~~**Privacy / Terms**~~ — Settings → LegalScreen (dietary 면책 연결)
5. **Explore 필터 확장** (difficulty, prep/cook 시간 범위)
6. **알림/푸시 운영** rules·functions 배포 점검, digest UX 다듬기
7. **성능:** 피드 페이지네이션, 이미지 캐시, 검색 인덱스
8. ~~**메시지 차단**~~ — 어느 쪽이든 차단하면 양쪽 메시지·메시지 알림이 막힘. 피드는 차단한 사람 쪽에서만 숨김
9. **(아이디어만)** 커스텀 칭호 생성 요청 — 유저가 원하는 칭호 신청 → 수동 승인. 지금은 구현하지 않음.

## 9. Legacy roadmap notes
- Phase 1-A/B, 2, 3 초안 목표였던 UI·Auth·팔로우·칭호는 앱에 반영됨
- “원탭 Remix”는 제품 결정상 제거 → **Fork this recipe**으로 대체
