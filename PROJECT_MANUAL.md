# JUBU 프로젝트 매뉴얼 (초보자용)

이 문서는 **코드를 잘 몰라도** 앱이 무엇인지, 어디까지 만들어졌는지, **어떻게 눌러서 확인하는지** 안내합니다.

**중요**
- 화면 기준: **Android 폰 / 에뮬레이터** (`flutter run -d android`)
- 앱 UI는 **영어**입니다. (이 매뉴얼만 한국어)
- Firebase **Auth** + **Firestore** (`recipes`, `users/{uid}`, `usernames/{handle}`, `chats`) + **Storage** 사진 업로드. 레시피 스트림 실패 시 Mock 폴백.

---

## 1. 앱이 뭔가요?

**JUBU** 는 어디서든 요리를 기록·공유하는 Flutter 앱입니다 (해외 거주·현지 재료·단위 차이를 염두에 둔 설계).

지금 할 수 있는 것:
- **Firebase Auth** 로그인 화면: **Sign in** / **Sign up** / **Continue as guest**
- **Sign up** / **가입 안 된 Sign in** / 게스트 → 온보딩(고유 닉네임·단위·식단) → 피드
- **이미 가입된 Sign in** → 바로 피드
- AppBar **벨** → 인앱 알림 (팔로우·메시지·별점 대기) / **설정** → Profile & units / Deactivate / Sign out
- Explore / Friends / Messages / My Log 하단 아이콘 탭에서 레시피·메시지 보기
- 카드 눌러 상세 보기 (세로 스크롤)
- **전역 단위 설정**(Metric ↔ Imperial)에 따라 상세 재료 단위 자동 변환
- **Start cooking mode** 로 단계별 요리 모드 + 타이머
- 요리 완료 후 **별점 대기** → Settings / 상세 스크롤 끝에서 별점·코멘트 제출
- 오른쪽 아래 **+** 로 새 레시피 / 요리 일지 작성 (갤러리 사진 포함)
- 왼쪽 아래 **버그 아이콘** → Debug hub (화면 이동·칭호 해금 데모)

푸시(FCM): Settings에서 **메시지/팔로우만** 옵트인 (기본 OFF). Cloud Function deploy 필요.

---

## 2. 앱 실행 방법

1. Cursor에서 `jubu` 폴더를 엽니다.
2. Android 에뮬레이터를 켜거나 폰을 USB로 연결합니다.
3. 터미널에서:

```bash
flutter run -d android
```

기기가 안 보이면 `flutter devices` 로 확인하세요.

성공 기준: **LoginScreen**(Sign in / Sign up / Continue as guest) → (프로필 없으면 온보딩) → 주황 AppBar **JUBU** + 설정 톱니바퀴, **하단** 아이콘 탭(돋보기·집·종이비행기·프로필), **+** 버튼.

---

## 3. 화면별 테스트 가이드 (지금 구현된 것)

### 3.0 로그인 (`LoginScreen` + `AuthGate` + `AuthService`)

앱을 켜면 Firebase 초기화 후 **AuthGate**가 인증 상태를 보고 화면을 고릅니다.

| 상태 | 화면 |
|------|------|
| 비로그인 | `LoginScreen` |
| 로그인 + 프로필 없음 / Sign up | `OnboardingScreen` |
| 로그인 + 프로필 있음 | `RecipeFeedScreen` |

**LoginScreen에서 확인할 것**
- 중앙 **JUBU** 로고 텍스트
- 소개: *Your cook diary & recipe companion*
- **Sign in** — Google → 프로필 있으면 피드, **없으면 온보딩(가입)**
- **Sign up** — Google → 온보딩 → 피드
- **Continue as guest** — 익명 → 온보딩(닉네임) → 피드

#### Google 로그인 테스트 (Android — 권장)

1. Firebase Console (`jubu-9d725`) → Authentication → **Google** 및 **Anonymous** 사용 설정
2. **필수: 디버그 SHA-1 등록** (이게 없으면 `sign_in_failed` / `ApiException: 10` / administrators 문구가 납니다)
   - 이 PC의 debug SHA-1:
     `72:51:49:91:4D:24:06:66:AC:E3:68:2B:04:57:3E:AB:C8:26:10:A3`
   - Firebase Console → 톱니바퀴 **Project settings** → **Your apps** → Android (`com.chulminator.jubu`)
   - **Add fingerprint** → 위 SHA-1 붙여넣기 → 저장
   - **Download google-services.json** → `android/app/google-services.json` 교체
   - 앱 완전 종료 후 `flutter clean` → `flutter run -d emulator-5554`
3. 확인: 새 `google-services.json`의 `oauth_client`에 `"client_type": 1` (Android) 항목이 생겨야 정상입니다. (지금 파일에는 Web `type: 3`만 있음)
4. **Sign up** → 계정 선택 → 온보딩 → **Start JUBU** → 피드
5. 설정 → **Sign out** → **Sign in** → 같은 계정이면 **온보딩 없이 피드**
6. 새 Google 계정으로 **Sign in**만 해도 → 온보딩(가입)으로 이동
7. 계정 선택 취소 시 로그인 화면 유지 (크래시 없음)

**"This operation is restricted to administrators only"**
- 학교/회사(Google Workspace) 계정은 관리자가 외부 앱 로그인을 막아 둔 경우가 많습니다 → **개인 Gmail**로 시도
- 위 SHA-1 / `google-services.json` 미등록이면 Play Services가 비슷하게 실패할 수 있음 → fingerprint 등록 후 json 재다운로드가 우선

SHA-1을 다시 뽑는 명령 (Android Studio JBR 기준):

```bash
"C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android
```

#### Google 로그인 테스트 (Chrome / Web)

Web은 OAuth **JavaScript origin** 등록이 필요합니다. 포트가 바뀔 때마다 `origin_mismatch` 가 납니다.

1. **고정 포트로 실행** (코드 기본값 `7357`):

```bash
flutter run -d chrome --web-port=7357
```

2. [Google Cloud Console](https://console.cloud.google.com/) → 프로젝트 **jubu-9d725** → **APIs & Services** → **Credentials**
3. OAuth 2.0 Client ID **Web client** (`…3mlsuhrdgkh1qof78nrllo0ti74pcajj…`) 선택
4. **Authorized JavaScript origins** 에 추가:
   - `http://localhost:7357`
   - `http://127.0.0.1:7357`
5. 저장 후 1~2분 기다렸다가 **Sign in** / **Sign up** 재시도
6. Firebase Console → Authentication → **Settings** → **Authorized domains** 에 `localhost` 포함 확인

**Error 400: origin_mismatch** 가 나오면: 브라우저 주소창의 `http://localhost:포트` 와 Console에 등록한 origin이 **완전히 같아야** 합니다 (포트 포함).

#### 게스트(Continue as guest) 테스트

1. **Continue as guest** 탭
2. **온보딩**에서 고유 닉네임 설정 → **Start JUBU** → 피드
3. 단위는 온보딩에서 고른 값 사용

#### 설정(톱니바퀴) 테스트

1. 피드 AppBar 오른쪽 **설정** 아이콘 → **오른쪽**에서 패널이 열림
2. **Profile photo** → 갤러리 선택 → 하단 My Log 아바타 변경 확인
3. **Profile & units** → Username / 단위 변경 후 Save (이미 쓰인 닉네임이면 에러). 닉네임이 바뀌면 그 계정 `recipes.username`도 같이 갱신
4. **Title badge** → 목록에서 장착할 칭호 선택 (None 가능)
5. **Deactivate account** → 확인 문구(레시피는 즉시 비공개, 30일 뒤 삭제) → 프로필·닉네임·Auth 삭제 후 로그인 화면. 그 계정 `recipes`는 `isPublic: false`와 `purgeAt`(30일 뒤)만 남고, 배포된 `purgeExpiredRecipes`가 그날 이후 문서를 지운다
6. **Sign out** → 로그인 화면으로 복귀

**참고:** 레시피는 `recipes`, 프로필은 `users/{uid}`, 닉네임 예약은 `usernames/{handle}`, 사진은 Storage입니다. Console에서 **Firestore Rules**와 **Storage Rules**를 모두 Publish해야 합니다.

**흰 화면만 보일 때 (Chrome)**  
- 앱을 **완전히 다시 실행** (`flutter run -d chrome --web-port=7357`). Hot reload만으로는 `web/index.html` 변경이 반영되지 않을 수 있습니다.

---

### 3.0-b 온보딩 · 전역 단위 설정 (`OnboardingScreen` + `UserProvider`)

**프로필이 없거나 Sign up / 게스트**일 때 온보딩이 뜹니다. 저장 시 `users/{uid}` + `usernames/{handle}`에 기록됩니다.

**온보딩에서 설정하는 것**
1. **Username** — 고유 핸들 (`@username`). 3–20자, 영문·숫자·밑줄. 남이 쓰면 저장 안 됨
2. **Measurement units** — **Metric** (g, ml) vs **Imperial** (oz, cup) 카드 선택
3. **Food preferences** — 칩은 약 세 줄. Korean, Chinese, Italian, Indian, Mexican, Vegetarian, Vegan, Nut-free, Seafood-free. 그 밖에는 입력해서 추가
4. **Start JUBU** — Firestore 저장 + `AuthService.completeOnboarding()` → 피드

**피드에서 다시 바꾸기**
- AppBar 오른쪽 **설정(톱니바퀴)** → **Profile & units**
- 단위를 바꾼 뒤 **Save** → 피드로 돌아옴

#### Metric ↔ Imperial 가 상세 재료에 바로 반영되는지 확인

1. 온보딩(또는 설정 → Profile & units)에서 **Metric** 선택 → **Start JUBU** / **Save**
2. Explore에서 **Spicy Braised Tofu** 등 카드 → 상세
3. **Ingredients**에서 `400 g`, `120 ml`처럼 **g / ml** 가 보이는지 확인
4. 뒤로 가 피드 → 설정 → Profile & units → **Imperial** 선택 → **Save**
5. 같은 레시피 상세를 다시 열면 (이미 열려 있으면 뒤로 갔다가 다시 진입) 재료가 약 **`14.11 oz`**, **`0.5 cup`** 로 바뀌는지 확인  
   - 상세는 `context.watch<UserProvider>().currentUser.preferImperial` 를 읽고 `UnitConverter`로 변환합니다.
6. `tbsp` / `tsp` 는 단위 설정과 관계없이 그대로여야 합니다.

AppBar의 시험관/자 **임시 토글은 제거**되었습니다. 단위는 온보딩/프로필에서만 바꿉니다.

---

### 3.1 피드 (`RecipeFeedScreen`)

**하단** 아이콘 탭 4개 + FAB(+) 입니다. (상단 AppBar에는 탭 없음)

| 아이콘 | 탭 | 무엇을 보나요? |
|--------|----|----------------|
| 집 | Friends (홈) | 팔로잉+추천 **랜덤 믹스** + **Food preferences로 앞/뒤** + **페이지네이션**. 카드: 사진·제목·**Prep/Cook·난이도**·별점/칭호/@·설명·`#tags` |
| 돋보기 | Explore | 검색 + 시간/dietary 필터 + **공개 글만** + **취향에 맞으면 앞, 피하면 뒤** + **한 번 본 순서는 기기에 저장** + **아래로 당기면 새 레시피** + **아래로 스크롤 시 다음 21장** + 사진 아래 `시간·난이도` |
| 말풍선 | Messages | 대화 목록 + **미읽음 뱃지** (탭·목록) |
| 원형 프로필 | My Log | 아바타·@닉·칭호 + **Followers \| Following** + 사진 3열 |

**설정 (톱니바퀴)**  
- 오른쪽 `endDrawer`  
- **Push notifications** / Profile photo / Profile & units / Awaiting rating / **Title badge** (휠) / **Blocked cooks** / **Privacy & Terms** / Deactivate / Sign out  
- Dietary 가이드는 Explore·상세 **Learn more** (+ Legal 화면에서도 링크)

**디버그 FAB**  
- 피드 **왼쪽 아래** 작은 버그 버튼 → `DebugHubScreen` (Feed / Detail / Create / Cooking / Pending / Rate / Login / Onboarding / 칭호 해금 데모 / pending 큐 추가)

**작성 화면 (`CreateRecipeScreen`)**  
Cover → Title → **Prep / Cook (min)** → **Difficulty** → Servings → Description → Hashtags → Ingredients → Steps  
저장 시 재료 이름으로 **dietaryFlags** 자동 계산 (nut/wheat/dairy/egg/soy/shellfish-free, veg/vegan, pregnancy-friendly*).  
**면책:** 키워드 휴리스틱일 뿐 — 알레르기·의료·임신 조언 아님. 작성/상세/Explore/가이드에 경고 문구.  
Username·칭호·별점은 UserProvider에서 자동 적용.

**Dietary 가이드 (`DietaryGuideScreen`)**  
Explore·상세 **Learn more**. 각 태그 의미 + 긴 면책 문구. (Settings drawer에는 두지 않음)

**Explore dietary 필터**  
검색 아래 **추천 키워드 칩** (`ExploreDietarySuggestions` — 지금은 기본 세트, 이후 취향 기반으로 교체). AND 조합. 텍스트 검색도 `vegan` 등 동의어 매칭.


카드를 누르면 **상세**로 이동합니다.  
사진이 회색+포크면 인터넷(Unsplash) 문제일 수 있습니다. 제목·별점은 보여야 합니다.

**Mock 샘플 (영문 UI 기준)**

| Title | Username | Title badge | Notes |
|-------|----------|-------------|--------|
| Spicy Braised Tofu | Chulmin | K-Banchan Craftsman | My Log에도 포함 (`current_user_me`) |
| Kimchi Bacon Pasta | Emily | Fusion Alchemist | |
| Beef Seaweed Soup | Alex | (없음) | |

---

### 3.2 상세 (`RecipeDetailScreen`)

피드 카드 → 상세.

**내 글 수정 / 삭제**
1. My Log에서 **내 글** 열기 (Explore에는 내 글이 안 나옴)
2. AppBar **연필** → 수정 후 Save changes / **휴지통** → Delete
3. 남의 글 하단 **Fork this recipe** → 내용 미리채움, 사진·스텝 수정 후 내 글로 저장 (`parentRecipeId` = 원글). **기본은 비공개**

**Explore**
- 검색·그리드 모두 **내 게시물 제외** (발견용). 내 글은 My Log.
- dietary 필터 칩 + 검색어로 태그/난이도 매칭. 필터는 **추정**이므로 Learn more 면책 확인.

**레이아웃:** 탭 없음. **한 화면 세로 스크롤**  
순서: 커버 사진 → 제목/시간/카테고리 → `@username` | 칭호 → 별점(+선택 코멘트) → 설명 → 해시태그 → **Ingredients** → **Steps** → **Comments**

**댓글:** `recipes/{id}/comments`. 로그인한 사람이 공개 글(또는 본인 글)에 최대 500자. `parentId`가 있으면 그 댓글의 대댓글이고, 한 단계만 허용한다. 본인 댓글, 레시피 작성자, 원댓글 작성자는 삭제 가능. 원댓글을 지우면 그 대댓글도 같이 지운다. 차단한 사람의 댓글은 숨긴다. 댓글에 적힌 닉네임은 글을 달 때의 이름이다.

**댓글 알림:** 레시피 작성자와, 대댓글이면 원댓글 작성자에게 `users/{uid}/notifications/comment_{recipeId}`. 본인 글에는 안 보낸다. 종에서 누르면 그 레시피 상세. 푸시는 기존 Push notifications 토글이 켜져 있을 때.

Cooking Mode를 **Done cooking**하면 바로 `RateRecipeScreen`이 열립니다.

**단위 변환 (전역 설정)**
- `UserProvider.currentUser.preferImperial` 값에 따라 자동 적용 (상세 AppBar 토글 없음)
- Metric: `400 g`, `120 ml`
- Imperial: 약 `14.11 oz`, `0.5 cup`
- `tbsp` / `tsp` 는 그대로
- 바꾸는 방법: §3.0 온보딩/프로필 설정 참고

**Store tip:** 재료에 tip이 있으면 Ingredients 아래 노란 💡 박스 (substitutions 입력/표시는 **없음**)

**하단 고정 버튼:** **Start cooking mode**

---

### 3.3 요리 모드 (`CookingModeScreen`)

상세 → **Start cooking mode**

확인할 것:
- 제목 + `Step 1 / N`, 오른쪽 **Close (X)**
- 큰 글씨 지침 (`AppTextStyles.cookingMode`)
- 좌우 스와이프 또는 **Previous / Next**
- `timerMinutes` 있는 단계: 큰 `MM:SS` + **Start / Pause / Reset**
- 마지막 단계 **Done cooking** → 바로 **Rate this cook** 화면
  (0점+빈 코멘트로 Submit하면 Settings **Awaiting your rating**에 남음)

타이머 있는 Mock 예: Spicy Braised Tofu step 3 (5분), Beef Seaweed Soup step 3 (20분)

---

### 3.4 별점 대기 → 제출

**Settings에 두는 이유:** My Log는 사진 아카이브로 두고, “할 일(별점)”은 Settings에서 모아 보는 편이 덜 섞입니다. (알림 탭이 생기면 거기로 옮겨도 됨)

1. Cooking Mode → **Done cooking** → 바로 `RateRecipeScreen` (기본 별점 **0**)
2. 별점/코멘트 입력 후 **Submit** → `satisfactionScore` / `ratingComment` 저장
3. **0점 + 코멘트 없음**으로 Submit → 평가 안 한 것으로 보고 Settings **Awaiting your rating**에 남음
4. Settings → **Awaiting your rating** → 목록에서 다시 Rate 가능

**칭호 해금 화면:** Debug hub → **Unlock title badge** → `TitleBadgeUnlockScreen` 축하 화면.

---

### 3.5 새 레시피 작성 (`CreateRecipeScreen`)

피드 **+** → **New recipe / cook log**

| 구역 | 입력 |
|------|------|
| Basics | Title, Description, Category(텍스트만), Cook time (minutes) |
| Cover photo | **Pick from gallery** (Android 앨범). 안 고르면 기본 Unsplash |
| Ingredients | Name / Amount / Unit. **Store tip** 은 fold(optional) |
| Steps | Instruction 필수. **Timer & photo (optional)** fold 안에 분·갤러리 사진 |
| Cook diary (optional) fold | Satisfaction 슬라이더, **Tags** (쉼표로 여러 개), Cook note |

**Save** 시:
- `authorId`는 로그인한 Firebase Auth `uid`
- `RecipeService.addRecipe`가 Firestore auto-id 문서를 만듦
- 실패하면 SnackBar만 뜨고, Mock에는 넣지 않음
- 성공하면 Friends / Explore 스트림에 새 카드가 뜨고, My Log에는 **이 uid로 쓴 글만** 보임

커버/스텝 사진은 당분간 **기기 로컬 경로 문자열**만 저장합니다. 다른 기기에서는 안 열릴 수 있습니다.

재료 또는 단계가 비어 있으면 저장되지 않고 SnackBar가 뜹니다.

---

### 3.6 Firestore 레시피 확인

1. Firebase Console → Firestore → Rules 에 `firestore.rules`가 배포돼 있는지 확인  
   (개발용: 로그인한 사용자만 `recipes` read/write. **출시 전에 본인 글만 수정**하도록 조여야 함)
2. 앱 로그인(Google 또는 게스트) 후 피드 진입
3. 홈·Explore는 서버의 공개 글만 보여 준다. 폰 속 샘플 목록은 붙이지 않는다
4. `+`로 레시피 저장 → Console `recipes`에 문서 추가, Explore에는 **타인 글만**, My Log에 내 글
5. Cooking Mode → Done cooking → 별점 제출 → 해당 문서 `satisfactionScore` / `ratingComment` 갱신
6. 0점 + 빈 코멘트 Submit → Firestore 레시피는 안 바꾸고, `users.pendingRatingIds`에 남음
7. 스트림 실패 → 샘플로 대체하지 않고, 마지막으로 받은 공개 목록을 유지한다

---

### 3.7 프로필 Firestore (`users/{uid}` + `usernames/{handle}`)

1. `firestore.rules`의 `users` / `usernames` 규칙을 Console에 **Publish**
2. 앱을 완전히 다시 실행한 뒤 로그인
3. 온보딩에서 닉네임 저장 시 `users/{uid}` + `usernames/{소문자핸들}` 생성
4. 같은 닉네임으로 다른 계정이 저장하면 실패 (고유)
5. **Deactivate** → 그 계정 레시피 비공개 + `purgeAt` → 두 문서 삭제 + Auth 사용자 삭제 시도
6. 저장 실패 시 닉네임 에러 또는 `Could not save your profile.`

---

### 3.8 Storage · Friends · 칭호 · 규칙

**Storage (사진)**
1. Firebase Console → Storage 사용 설정 후 `storage.rules` Publish
2. 레시피 작성 시 갤러리 커버/스텝 사진 → Storage URL이 Firestore에 저장
3. 설정 → Profile photo도 Storage URL로 저장
4. 업로드 실패 시 `Could not upload photos…` SnackBar

**Friends / Followers / Following**
1. Explore/시드 글 상세 또는 Cook profile에서 **Follow**
2. Friends 탭에 팔로우한 `authorId`의 글만 표시
3. My Log / Cook profile 상단 **Followers | Following** → 목록 (탭·언팔로우 가능)
4. Follow 시 내 `followingUids` + 상대 `followerUids` 동시 갱신 (`firestore.rules` Publish 필요)

**칭호 해금**
| 조건 | 칭호 |
|------|------|
| 첫 레시피 저장 | Weeknight Warrior |
| 첫 별점 제출 (0점 스킵 제외) | K-Banchan Craftsman |
| 첫 팔로우 | Fusion Alchemist |
| 별점 제출 3회 | Trader Joe Explorer |

해금 시 축하 화면이 뜹니다. Settings에서 장착 가능.

**보안 규칙 (다시 Publish)**
- `recipes`: 읽기는 **작성자** 또는 **공개 글** (`isPublic`이 없으면 공개로 본다). 목록 쿼리는 `isPublic == true`만 쓴다. 작성은 본인 authorId + `isPublic` bool / 수정은 작성자 전체 또는 **별점 필드만** 또는 **remixCount만** 타인 가능 / 삭제는 작성자
- `users`: 읽기(로그인) / 생성·삭제는 본인 / 수정은 본인 또는 **남의 `followerUids`에 자기 uid만** add/remove
- `users/.../notifications`: 본인 읽기·read 갱신 / follow·message는 타인이 생성 / pending_rating은 본인 생성
- `usernames`: 읽기(로그인) / 생성은 본인 uid / 삭제는 본인 / 수정 불가
- Storage: `users/{uid}/**`, `recipes/{uid}/**` 본인만 쓰기

---

### 3.9 인분 · 리믹스 · Messages

**Servings**
1. 상세에서 **Servings** +/- → 재료량이 비율로 바뀜 (단위 변환도 유지)
2. 작성 시 **Servings (base)** 입력 (기본 2). 옛 글은 기본 2인분으로 취급

**Fork this recipe (참고 레시피)**
1. 남의 글 상세 → **Fork this recipe**
2. 폼이 원글 내용으로 채워짐 → 사진·재료·스텝 수정 → Save
3. 내 글로 저장되고 원글에 `parentRecipeId`로 연결, 원글 `remixCount` +1
4. 포크는 **Private**로 시작한다. 저장 전에 **Public**으로 바꿀 수 있다
5. 포크 글의 **Inspired by another cook on JUBU** → 원글 상세. 원글이 비공개이고 내 글이 아니면 열리지 않는다
6. 원글의 **N versions** → 그 글의 **공개** 포크 목록. 비공개 포크는 목록에 없고 My Log에만 있다

**공개 범위**
- 작성·수정 화면에서 **Private / Public**을 고른다. 직접 만든 글은 기본 Public
- Private는 My Log와 본인 프로필에만 보이고, Friends·Explore·다른 사람 프로필에서는 빠진다. 규칙이 배포되면 다른 로그인 사용자는 그 문서를 읽지도 못한다
- `isPublic`이 없는 예전 글은 Public으로 본다

**Messages**
1. 프로필/상세 **Message**로 대화 시작 → Firestore `chats`에 저장
2. 하단 Messages 탭에서 내 대화 목록 확인 (앱 껐다 켜도 유지)
3. `firestore.rules`의 `chats` 규칙을 Publish해야 전송·목록이 동작

### 3.10 인앱 알림 (`NotificationsScreen`)

1. 피드 AppBar **벨** → 알림 목록 (미읽음이면 숫자 뱃지)
2. **묶음(digest):** 메시지·팔로우는 각각 **한 줄**만 유지  
   - `Unread messages` — “@emily and 2 others messaged you”  
   - `New followers` — “@alex and 1 other started following you”  
   - 읽음 처리 전까지 같은 줄이 갱신됨 (건별로 안 쌓임)
3. 탭 → Messages 목록 / Followers 목록 / 별점 화면. **Mark all read** 가능
4. 채팅방에 들어가 메시지를 읽으면 그 사람 메시지 알림은 벨에서 빠진다. 아직 안 읽은 다른 사람이 있으면 그 줄만 남는다.
4. `firestore.rules` notifications Publish 필요

### 3.11 푸시(FCM) — 메시지·팔로우만 (옵트인)

**언제 잠금화면에 뜨나 (앱이 꺼져 있어도)**

| 상황 | 조건 | 결과 |
|------|------|------|
| Emily가 민수에게 채팅 | 민수가 Settings → **Push notifications** ON + Function deploy됨 | 민수 폰: “New message / @emily: …” |
| Emily가 민수를 Follow | 민수가 **Push notifications** ON + Function deploy | 민수 폰: “New follower / @emily started following you” |
| 위와 같지만 스위치 OFF | (기본값) | **푸시 없음**. 앱 켜면 벨 인박스에만 쌓임 |
| 별점 대기 | — | **푸시 안 함** (인박스만) |

**배포 (한 번)**
```bash
cd functions && npm install
firebase deploy --only functions
```
Blaze 요금제 + Android에서 알림 권한 허용 필요.

### 3.12 메시지 미읽음 뱃지

1. Emily가 메시지 보냄 → 민수 하단 Messages 아이콘에 숫자, 목록 줄에 **1**
2. 민수가 채팅방 입장 → `markRead` → 탭 뱃지와 벨의 메시지 알림이 사라짐

---

## 4. 구현 체크리스트 (현재)

- [x] 앱 실행 / JUBU AppBar
- [x] 하단 아이콘 탭 Explore / Friends / Messages / My Log + FAB(+)
- [x] 피드 카드: 사진·제목·별점·태그·작성자·칭호
- [x] 상세 세로 스크롤 + 단위 변환 테스트 아이콘
- [x] 요리 노트 카드 (별점·태그·메모)
- [x] Cooking Mode (PageView·타이머·Done cooking)
- [x] 별점 대기 큐 (Settings) + Rate 화면(별·코멘트) + Done cooking 직후 표시
- [x] CreateRecipeScreen (갤러리·다중 태그·fold 옵션)
- [x] Title badge 장착 + 활동 해금 (첫 글/별점/팔로우/3회 요리)
- [x] Debug hub FAB (화면 네비게이션)
- [x] Firestore 레시피 CRUD (스트림 피드, 작성, 별점, 시드, Mock 폴백)
- [x] 유저 프로필 Firestore + awaiting `pendingRatingIds`
- [x] Firebase Storage 사진 업로드
- [x] Friends = followingUids + Detail Follow
- [x] My Log / 프로필 Followers·Following 바 + 목록
- [x] Firestore/Storage 보안 규칙 강화
- [x] 인분(Servings) 조절 (상세 스케일)
- [x] Explore에서 내 글 제외 (+ 검색)
- [x] Explore dietary 필터 + Dietary tags 가이드/면책
- [x] 시드 고정 id + 중복 샘플 정리
- [x] Fork this recipe (참고 원글 + 작성 화면에서 수정)
- [x] 내 글 수정 (상세 Edit)
- [x] Messages Firestore 저장 (chats + messages)
- [x] 인앱 알림 (벨 + `users/{uid}/notifications`)
- [x] 메시지 미읽음 뱃지 (탭 + 목록)
- [x] My Log 프로필 헤더
- [x] FCM 옵트인 푸시 (메시지·팔로우) + Cloud Function
- [x] Prep/Cook time + Difficulty (easy/medium/hard)
- [x] Dietary flags 자동 감지 (재료 → flags + sys_ 태그)
- [x] Push notifications 통합 토글 / Title badge 휠 피커 화면

### 아직 안 함 / 나중에 꼭 (PROJECT_SPEC §7–§8)
- [ ] **홈/Explore 추천 알고리즘 고도화** (§7 — 지금은 placeholder + 믹스 골격만)
- [ ] Explore 검색 키워드 취향 개인화
- [x] Block / Report (`blockedUids`, `reports`, ⋯ 메뉴)
- [x] Friends 팔로잉+추천 랜덤 믹스 (`buildFriendsHomeFeed`, 고정 순서 없음)
- [x] Privacy & Terms (`LegalScreen`)
- [x] Explore 필터 확장 (≤15/30/45/60m, dietary; 난이도 필터는 일단 제외)
- [x] 홈·Explore 클라이언트 페이지네이션 (12개씩)
- [ ] Firestore 커서 페이지네이션·검색 인덱스 (데이터 커지면)

**Block/Report 사용:** 남의 레시피·프로필 AppBar **⋯** → Report 또는 Block. Settings → Blocked cooks에서 Unblock.  
차단하면 그 사람 글이 피드에서 빠지고, **양쪽 모두 메시지를 보낼 수 없다.** 서로 팔로우 중이면 그 연결도 끊겨 Followers / Following 숫자가 줄어든다. Unblock해도 팔로우는 자동으로 돌아오지 않는다. 채팅 입력창은 “You can't message this cook.” 받은 편지함·벨에서도 그 사람 메시지는 숨긴다. Unblock하면 다시 메시지를 보낼 수 있다. 채팅 화면 상단 닉네임을 누르면 그 사람 프로필로 간다.  
`firestore.rules`의 `reports`와 **채팅 차단 규칙**을 Publish해야 실제로 거절된다.

---

## 5. 코드 지도 (어디를 보면 되나요?)

```text
lib/
├── main.dart                          ← 앱 시작, AuthGate
├── core/
│   ├── constants/app_colors.dart      ← 색
│   ├── constants/app_text_styles.dart ← 글자 스타일 (cookingMode 포함)
│   └── utils/unit_converter.dart      ← g/oz, ml/cup
└── features/
    ├── recipe/
    │   ├── models/recipe_model.dart
    │   ├── services/mock_recipe_service.dart
    │   │     getRecipes / getMyRecipes / addRecipe
    │   │     addPendingRating / getPendingRatings / submitPendingRating
    │   │     hasRated / isPendingRating
    │   └── views/
    │         recipe_feed_screen.dart
    │         recipe_detail_screen.dart
    │         create_recipe_screen.dart
    │         pending_ratings_screen.dart
    │         rate_recipe_screen.dart
    ├── cooking_mode/views/cooking_mode_screen.dart
    ├── debug/views/debug_hub_screen.dart
    └── auth/
          views/login_screen.dart
          views/title_badge_unlock_screen.dart
          providers/user_provider.dart
```

### 데이터 모델 요약 (`recipe_model.dart`)

- **Ingredient:** `name`, `amount`, `unit`, `storeTip?`  
  (`substitutions` 필드는 **제거됨**)
- **RecipeStep:** `stepNumber`, `instruction`, `timerMinutes?`, `imagePath?` (갤러리 로컬 경로)
- **RecipeModel:** `id`, `title`, `description`, `authorId`, `username`, `authorTitle?`, `imageUrl`, `category`, `cookingTimeMinutes`, `ingredients`, `steps`, `satisfactionScore` (기본 5.0), `hashtags`, `cookNote?`, `ratingComment?`, `parentRecipeId?`, `remixCount`, `isPublic` (없으면 공개), `createdAt`

### 단위 변환 (`unit_converter.dart`)

| 방향 | 공식 |
|------|------|
| g → oz | ÷ 28.3495 |
| oz → g | × 28.3495 |
| ml → cup | ÷ 240.0 (미국 법정 cup) |
| cup → ml | × 240.0 |

`formatAmount`: 소수 최대 2자리, 끝 0 제거.

### 색 / 글자 바꾸기

- 색: `lib/core/constants/app_colors.dart` 의 `Color(0xFF......)`
- 글자: `lib/core/constants/app_text_styles.dart` (`title`, `subtitle`, `body`, `cookingMode` 등)

화면이 이미 이 상수를 쓰므로, 숫자만 바꾸고 앱을 다시 실행하면 반영됩니다.

---

## 6. 자주 보는 문제

| 증상 | 원인 / 대응 |
|------|-------------|
| 사진이 안 보임 | Unsplash 네트워크. 제목·텍스트는 보여야 정상 |
| 갤러리 선택 안 됨 | Android 사진 권한 허용. `image_picker` + Manifest 권한 필요 |
| 새 글이 My Log에 없음 | Save 시 author는 `Me` / `current_user_me` 여야 함 |
| `flutter test` 실패 | 예전 Hello World 테스트일 수 있음. 기능 확인은 `flutter run` 우선 |
| 분석기 `MyApp` 오류 | 앱 클래스는 `MainApp`. 옛 테스트 이름 불일치 |

작업 이력은 `CHANGELOG.md` (최신이 위)를 보세요.  
제품·아키텍처 기준 + **미래 추천 알고리즘 메모**는 `PROJECT_SPEC.md` (§7) 입니다.  
일상 구현 디테일은 이 MANUAL이 더 자주 갱신됩니다.
