# CHANGELOG

JUBU 작업 이력입니다. **최신 항목이 위에** 오도록 적습니다.

기록 형식:

- **날짜/시간:** 작업을 끝낸 시각
- **작업 번호:** 요청 단위를 구분하는 번호 (예: TASK-001)
- **생성/수정된 파일:** 실제로 만든·고친 파일 경로
- **핵심 로직 요약:** 무엇을 넣었는지 한눈에 보이게

---

## [2026-12-17 12:40] [design] Home screen name is Jubu

- **생성/수정된 파일**
  - `android/app/src/main/AndroidManifest.xml`
  - `CHANGELOG.md`
- **핵심 변경**
  - 홈 화면 앱 이름을 jubu에서 Jubu로 바꿨다.

## [2026-12-17 12:30] [design] Shrink the home screen icon so the circle does not crop it

- **생성/수정된 파일**
  - `logo/jubu-icon.png`
  - `android/app/src/main/res/mipmap-*/ic_launcher.png`
  - `android/app/src/main/res/mipmap-*/ic_launcher_foreground.png`
  - `CHANGELOG.md`
- **핵심 변경**
  - 홈 화면 동그라미가 글자 모서리를 자르지 않도록 JU / BU를 조금 줄였다.

## [2026-12-17 12:05] [design] Home screen icon is the stacked JUBU mark

- **생성/수정된 파일**
  - `logo/jubu-icon.png`
  - `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml`
  - `android/app/src/main/res/values/colors.xml`
  - `android/app/src/main/res/mipmap-*/ic_launcher.png`
  - `android/app/src/main/res/mipmap-*/ic_launcher_foreground.png`
  - `CHANGELOG.md`
- **핵심 변경**
  - 홈 화면 아이콘을 기존 글자를 잘라 JU / BU 두 줄로 쌓은 그림으로 바꿨다. 앱 안 로고와 스플래시는 그대로다.

## [2026-12-17 11:30] [feature] Notify cooks about comments

- **생성/수정된 파일**
  - `lib/features/notifications/models/app_notification.dart`
  - `lib/features/notifications/services/notification_service.dart`
  - `lib/features/notifications/views/notifications_screen.dart`
  - `lib/features/recipe/views/recipe_comments_section.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `firestore.rules`
  - `functions/index.js`
  - `사용설명서.md`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 내 레시피에 댓글이 달리거나 내 댓글에 대댓글이 달리면 종에 한 줄. 같은 레시피는 최신 글로 갱신되고, 누르면 그 레시피가 열린다.
  - 잠금 화면 푸시는 기존 Push notifications가 켜져 있을 때 댓글도 보낸다.

## [2026-12-17 11:05] [feature] Replies under a comment

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_comment.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `lib/features/recipe/views/recipe_comments_section.dart`
  - `firestore.rules`
  - `사용설명서.md`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 댓글의 **Reply**로 그 댓글 아래에 대댓글을 단다. `parentId`가 원댓글을 가리키고, 대댓글에는 다시 달 수 없다.
  - 원댓글을 지우면 그 대댓글도 같이 지운다. 원댓글 작성자도 대댓글을 지울 수 있다.

## [2026-12-17 10:45] [feature] Comments under a recipe

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_comment.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `lib/features/recipe/views/recipe_comments_section.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `firestore.rules`
  - `사용설명서.md`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 레시피 상세 순서 아래에 댓글을 단다. `recipes/{id}/comments`, 오래된 글이 위. 본인 댓글과 레시피 작성자는 지울 수 있다.
  - `firestore.rules`를 서버에 올렸다. 댓글 저장과, 작성자만 비공개 레시피를 읽는 잠금이 같이 적용된다.

## [2026-12-16 15:55] [feature] Update recipe names when the username changes

- **생성/수정된 파일**
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `사용설명서.md`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 닉네임을 저장하면 그 계정이 쓴 레시피의 `username`도 새 핸들로 고친다. 이미 같은 이름인 글은 쓰지 않는다.

## [2026-12-16 15:15] [feature] Private recipes for 30 days after account deletion

- **생성/수정된 파일**
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/auth/views/legal_screen.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `functions/index.js`
  - `사용설명서.md`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 계정 삭제 확인에, 레시피는 바로 비공개이고 30일 뒤 삭제된다고 안내한다.
  - 삭제 시 그 계정의 레시피에 `isPublic: false`와 `purgeAt`(30일 뒤)을 넣는다. `purgeExpiredRecipes`가 매일 기한이 지난 문서를 지운다. 함수를 배포해야 실제로 지워진다.
  - 홈과 Explore는 서버의 공개 글만 보여 준다. 폰 속 샘플과 조회 실패 시 샘플 대체는 뺐다.

## [2026-12-14 14:30] [data] Mark existing recipes public

- **생성/수정된 파일**
  - Firestore `recipes` (데이터)
  - `CHANGELOG.md`
- **핵심 변경**
  - `isPublic` 칸이 없던 레시피 7개에 `isPublic: true`를 넣었다. 이미 칸이 있던 글은 건드리지 않았다.

## [2026-12-14 14:20] [security] Keep private recipes readable only by the author

- **생성/수정된 파일**
  - `firestore.rules`
  - `firestore.indexes.json`
  - `firebase.json`
  - `lib/features/recipe/services/recipe_service.dart`
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 비공개 레시피는 작성자만 읽는다. 피드·다른 사람 프로필·공개 포크 목록은 `isPublic == true`만 조회한다.

## [2026-12-14 14:15] [feature] Open a recipe's public forks

- **생성/수정된 파일**
  - `lib/features/recipe/services/recipe_service.dart`
  - `lib/features/recipe/views/recipe_versions_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 포크 글에서 원글을 열고, 원글에서 공개 포크 목록을 본다. 비공개 포크는 그 목록에 없다.

## [2026-12-11 15:08] [feature] Apply food preferences to home and search

- **생성/수정된 파일**
  - `lib/features/recipe/services/recipe_recommend.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `test/recipe_recommend_test.dart`
  - `PROJECT_MANUAL.md`
  - `PROJECT_SPEC.md`
  - `사용설명서.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Food preferences가 홈과 검색 순서에 반영된다. 맞는 글은 앞으로, Seafood-free·Nut-free처럼 피하는 글은 뒤로 간다.

## [2026-12-11 15:03] [fix] Fit food preference chips on three lines

- **생성/수정된 파일**
  - `lib/features/auth/models/cuisine_catalog.dart`
  - `lib/features/auth/views/onboarding_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 취향 칩을 아홉 개로 줄여 약 세 줄에 맞춘다. Nut-free와 Seafood-free는 남긴다.

## [2026-12-11 14:53] [feature] Add skip-food chips to preferences

- **생성/수정된 파일**
  - `lib/features/auth/models/cuisine_catalog.dart`
  - `lib/features/auth/views/onboarding_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 취향 칩에 Nut-free, Dairy-free, Egg-free, Wheat-free, Soy-free, Shellfish-free, Seafood-free를 넣었다.

## [2026-12-11 14:50] [feature] Show diets on the food preference chips

- **생성/수정된 파일**
  - `lib/features/auth/models/cuisine_catalog.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 취향 칩에서 Japanese와 Thai를 빼고 Vegan, Vegetarian을 넣었다.

## [2026-12-11 14:48] [copy] Call taste picks food preferences

- **생성/수정된 파일**
  - `lib/features/auth/views/onboarding_screen.dart`
  - `PROJECT_MANUAL.md`
  - `사용설명서.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 취향 제목을 Food preferences로 바꿨다. 요리와 식단을 한 목록에서 고른다.

## [2026-12-11 14:36] [feature] Type to add a cuisine preference

- **생성/수정된 파일**
  - `lib/features/auth/models/cuisine_catalog.dart`
  - `lib/features/auth/views/onboarding_screen.dart`
  - `PROJECT_MANUAL.md`
  - `사용설명서.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 취향은 목록 검색이 아니라 입력해서 칩으로 추가한다. Vegan은 요리가 아니라 식단이지만, 쳐서 넣을 수 있다.

## [2026-12-11 14:30] [feature] Search specific cuisine preferences

- **생성/수정된 파일**
  - `lib/features/auth/models/cuisine_catalog.dart`
  - `lib/features/auth/views/onboarding_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 취향 칩은 나라·음식 이름만 보여 준다. 나머지는 검색으로 정해 둔 목록에서만 고른다. 지역으로 묶은 이름은 없다.

## [2026-12-11 13:55] [fix] Fill recipe covers that had no photo

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_photos.dart`
  - `lib/features/recipe/models/recipe_model.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `lib/core/widgets/jubu_photo.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `assets/food/`
  - `pubspec.yaml`
  - `CHANGELOG.md`
- **핵심 변경**
  - 끊긴 표지 주소 두 개를 열리는 사진으로 바꿨다. 주소가 비었거나 이 폰에서 열리지 않으면 앱에 넣어 둔 음식 사진이 대신 나온다.

## [2026-12-11 13:45] [feature] Private forks and a public switch

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_model.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `lib/features/recipe/services/recipe_recommend.dart`
  - `PROJECT_MANUAL.md`
  - `PROJECT_SPEC.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 다른 사람 레시피를 포크하면 기본 비공개로 저장한다. 직접 만든 글과 포크 모두 작성·수정에서 Private / Public을 고른다. 비공개 글은 홈, 검색, 다른 사람 프로필에 나오지 않는다.

## [2026-12-11 13:10] [fix] Save Explore order with SharedPreferences

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `pubspec.yaml`
  - `pubspec.lock`
  - `CHANGELOG.md`
- **핵심 변경**
  - 검색 화면 레시피 순서를 `shared_preferences`에 저장한다. 플러그인 연결이 아직 없어도 저장 실패는 삼키고 그리드는 연다.

## [2026-12-11 13:05] [fix] Keep the Explore grid until a pull refresh

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `PROJECT_MANUAL.md`
  - `pubspec.yaml`
  - `pubspec.lock`
  - `CHANGELOG.md`
- **핵심 변경**
  - 검색 화면에 한 번 나온 레시피 순서를 기기 파일에 저장해 다시 열어도 같게 보여 준다. 아래로 당기면 아직 화면에 없던 레시피가 앞으로 온다.

## [2026-12-11 12:55] [fix] Upload recipe photos at feed size

- **생성/수정된 파일**
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - 레시피 표지와 단계 사진은 긴 변 1080px, JPEG 80으로 줄인 뒤 올린다. 이미 올라간 원본은 그대로다.

## [2026-12-11 12:30] [fix] Show feed photos from a small cached copy

- **생성/수정된 파일**
  - `lib/core/widgets/jubu_photo.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `lib/features/recipe/views/follow_list_screen.dart`
  - `pubspec.yaml`
  - `pubspec.lock`
  - `CHANGELOG.md`
- **핵심 변경**
  - 홈·검색·본인 화면은 칸을 먼저 그리고, 화면 크기에 맞춘 작은 사진을 채운다. 한 번 받은 사진은 다음 실행에도 다시 받지 않는다.

## [2026-12-11 11:25] [fix] Keep the screen up while follow saves

- **생성/수정된 파일**
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `lib/features/recipe/views/follow_list_screen.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - Follow는 목록 두 칸만 고친다. 누른 뒤 프로필과 글을 다시 받아 화면 전체를 로딩으로 바꾸지 않는다.

## [2026-12-11 11:15] [fix] Clear read message alerts and one-sided follows

- **생성/수정된 파일**
  - `lib/features/notifications/services/notification_service.dart`
  - `lib/features/messages/services/message_service.dart`
  - `lib/features/auth/services/user_service.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/follow_list_screen.dart`
  - `firestore.rules`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 채팅을 읽으면 벨의 메시지 알림이 사라진다. 안 읽은 다른 사람이 있으면 그 사람만 한 줄에 남는다.
  - 한쪽 목록에만 남은 팔로우는 끊고 버튼을 Follow로 맞춘다. 언팔로우가 목록 불일치로 실패하지 않는다.

## [2026-12-11 11:05] [fix] Open a cook from chat and keep follow counts in sync

- **생성/수정된 파일**
  - `lib/features/messages/views/messages_screen.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/auth/services/user_service.dart`
  - `lib/features/moderation/views/moderation_actions.dart`
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `lib/features/auth/views/legal_screen.dart`
  - `firestore.rules`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 채팅 상단 닉네임을 누르면 그 사람 프로필로 간다.
  - 차단하면 서로 팔로우가 끊기고 Followers / Following 숫자가 바로 줄어든다. 프로필 저장이 예전 숫자로 덮어쓰지 않는다. Unblock해도 팔로우는 자동으로 돌아오지 않는다.

## [2026-12-11 10:43] [fix] Shorten the login logo hold to 1 second

- **생성/수정된 파일**
  - `lib/core/widgets/jubu_logo.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - GIF 마지막 프레임을 유지하는 시간을 1.8초에서 1초로 줄인다.

## [2026-12-11 10:42] [fix] Restore GIF speed, then settle to the still logo

- **생성/수정된 파일**
  - `lib/core/widgets/jubu_logo.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - GIF를 줄여 디코딩하던 설정을 빼서 프레임 속도가 원래대로 돌아온다. 마지막 프레임을 1.8초 유지한 뒤 정지 로고로 바뀐다.

## [2026-12-11 10:40] [fix] Keep the last frame of the login GIF

- **생성/수정된 파일**
  - `lib/core/widgets/jubu_logo.dart`
  - `logo/jubu-gif.gif`
  - `CHANGELOG.md`
- **핵심 변경**
  - 로그인 GIF는 한 번 재생되고 마지막 프레임에서 멈춘다. 중간에 정지 PNG로 갈아타지 않는다.

## [2026-12-11 09:55] [fix] Hold the login logo before it settles

- **생성/수정된 파일**
  - `lib/core/widgets/jubu_logo.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - GIF가 끝나면 마지막 자세를 1.8초 유지한 뒤 정지 로고로 줄인다. 그동안 GIF는 다시 재생하지 않는다.

## [2026-12-09 15:40] [fix] Stop the logo from blanking the screen

- **생성/수정된 파일**
  - `lib/core/widgets/jubu_logo.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - GIF 프레임을 직접 버리고 있던 재생기를 제거. Flutter 이미지 위젯이 한 번(3.25초) 재생한 뒤 PNG로 바꾼다.
  - Pixel API 35 가상 기기는 다음 부팅부터 GPU host를 쓴다.

## [2026-12-09 15:10] [chore] Publish rules and the push function

- **생성/수정된 파일**
  - `.firebaserc`
  - `functions/package.json`
  - `functions/.gitignore`
  - `CHANGELOG.md`
- **핵심 변경**
  - `jubu-9d725`에 Firestore 규칙을 배포했다. 푸시 함수 `sendPushOnNotification`은 Node.js 22로 us-central1에 올라갔다.
  - 잠금 화면 알림은 앱 설정 Push notifications가 켜져 있고, 폰에 알림 권한이 있을 때 나온다.

## [2026-12-09 15:00] [feat] One bell line each for messages and follows

- **생성/수정된 파일**
  - `lib/features/notifications/services/notification_service.dart`
  - `lib/features/notifications/views/notifications_screen.dart`
  - `firestore.rules`
  - `functions/index.js`
  - `CHANGELOG.md`
- **핵심 변경**
  - 메시지는 `digest_messages` 한 줄, 팔로우는 `digest_follows` 한 줄. 읽기 전까지 “@emily and 2 others …”로 갱신되고, 읽은 뒤 다음 알림은 새로 시작한다.
  - 그 줄을 누르면 메시지 목록 또는 팔로워 목록으로 간다. 별점 대기는 레시피마다 한 줄.
  - 잠금 화면 푸시는 그 줄이 갱신될 때, 설정이 켜져 있고 Function이 배포된 경우에만 나간다.

## [2026-12-09 13:50] [feat] Block closes messages both ways

- **생성/수정된 파일**
  - `lib/features/messages/services/message_service.dart`
  - `lib/features/messages/views/messages_screen.dart`
  - `lib/features/notifications/models/app_notification.dart`
  - `lib/features/notifications/views/notifications_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `lib/features/moderation/views/moderation_actions.dart`
  - `lib/features/auth/views/legal_screen.dart`
  - `lib/features/auth/models/user_model.dart`
  - `firestore.rules`
  - `PROJECT_SPEC.md`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 어느 쪽이든 차단하면 메시지 전송과 메시지 알림이 막힌다. 받은 편지함과 벨에서는 내가 차단한 사람의 메시지가 빠진다.

## [2026-12-09 13:35] [fix] Stop the logo GIF from blacking out the screen

- **생성/수정된 파일**
  - `lib/core/widgets/jubu_logo.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - GIF 프레임을 화면에서 빼기 전에 버리던 것을 고침. 한 번 재생 후 PNG로 바뀌는 동작은 유지.

## [2026-12-09 13:10] [fix] Play the login logo GIF once

- **생성/수정된 파일**
  - `lib/core/widgets/jubu_logo.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - 로그인 GIF는 한 번만 재생하고, 끝나면 정지 PNG 로고로 바뀐다.

## [2026-12-09 11:30] [fix] Keep the ladle swing inside the logo

- **생성/수정된 파일**
  - `lib/core/widgets/jubu_logo.dart`
  - `lib/features/auth/views/login_screen.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - GIF는 국자가 위로 올라가는 프레임까지 포함. 로그인 로고는 화면 너비의 84%로 조금 줄임.
  - 정지 PNG는 손잡이 끝이 깎이지 않게 여백을 조금 남김.

## [2026-12-09 11:25] [fix] Enlarge logo by cropping transparent margin

- **생성/수정된 파일**
  - `lib/core/widgets/jubu_logo.dart`
  - `lib/features/auth/views/login_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - 1920×1080 여백을 자르고 글자만 키움. 로그인·홈 AppBar 모두 확대.

## [2026-12-09 11:20] [fix] Logo transparent background

- **생성/수정된 파일**
  - `lib/core/widgets/jubu_logo.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - PNG/GIF 뒤에 깔았던 검은 판 제거. 에셋 투명 배경 그대로 표시.

## [2026-12-09 10:35] [step] JUBU wordmark on login and home

- **생성/수정된 파일**
  - `pubspec.yaml`
  - `lib/core/widgets/jubu_logo.dart`
  - `lib/features/auth/views/login_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - 로그인: `logo/jubu-gif.gif`. 홈 AppBar: `logo/jubu-start.png`.
  - 에셋 배경이 검정이라 검은 판 위에 표시.

## [2026-12-01 18:30] [fix] Home badge placement, Explore bold meta, seed upsert

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - 홈: 칭호를 별점 옆 → **@username 옆**.
  - Explore 그리드 메타 볼드.
  - 시드: 배치 upsert + 로컬 카탈로그 merge (6장만 보이던 문제 대응).

## [2026-12-01 18:25] [step] Explore infinite scroll + grid meta

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - Explore/홈: 9개씩 인스타형 무한 스크롤 + 화면이 짧으면 자동 추가 로드.
  - Explore 셀: 사진 아래 `총시간 · 난이도` 한 줄.
  - 시드 ensure가 누락 `seed_*`를 다시 채우도록 정리.

## [2026-12-01 18:20] [step] Fork label, drop difficulty filter, ~30 seeds

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `PROJECT_MANUAL.md` / `사용설명서.md` / `CHANGELOG.md`
- **핵심 변경**
  - CTA: Cook your version → **Fork this recipe**.
  - Explore 필터에서 난이도 칩 제거 (시간·dietary 유지).
  - Mock/시드 레시피 약 **30개** (벌크 더미 + 기존 핸드크래프트).

## [2026-12-01 18:15] [step] Random mix, filters, pagination, seed dummies

- **생성/수정된 파일**
  - `lib/features/recipe/services/recipe_recommend.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `lib/features/moderation/views/report_sheet.dart`
  - `lib/features/auth/views/legal_screen.dart`
  - `PROJECT_MANUAL.md` / `CHANGELOG.md`
- **핵심 변경**
  - 홈 믹스: 고정 3/3 제거 → 카드마다 랜덤 선택.
  - 시드 더미 추가(easy/hard/시간 다양) + `patchSeedMetadata`.
  - Block 복구: Settings·프로필 Unblock. Report는 앱에서 철회 불가 명시.
  - Explore: 난이도·총시간 필터. 홈/Explore 12개씩 페이지네이션.

## [2026-12-01 18:05] [step] Block/Report, friends mix, Privacy & Terms

- **생성/수정된 파일**
  - `lib/features/moderation/**`
  - `lib/features/auth/models/user_model.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/auth/views/legal_screen.dart`
  - `lib/features/recipe/services/recipe_recommend.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `firestore.rules`
  - `PROJECT_SPEC.md` / `PROJECT_MANUAL.md` / `CHANGELOG.md`
- **핵심 변경**
  - Block (`blockedUids`) + Report (`reports`) + Settings 차단 목록.
  - 홈: 팔로잉/추천 ~3씩 믹스 + 셔플 (당겨서 새로고침 시 재섞기).
  - Privacy & Terms 화면 (dietary 면책 연결).
  - §7 추천 알고리즘 본체는 보류.

## [2026-12-01 17:55] [docs] SPEC future recommend + backlog

- **생성/수정된 파일**
  - `PROJECT_SPEC.md`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - SPEC §7: 홈 추천·Explore 키워드 추천 **반드시 나중에 구현** 명시.
  - SPEC §8 + MANUAL 체크리스트: 다음 백로그 (Block/Report, Friends 정책, Legal 등).

## [2026-12-01 17:50] [step] Title badge wheel picker

- **생성/수정된 파일**
  - `lib/features/auth/views/title_badge_screen.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - Title badge 선택: `CupertinoPicker` 휠 + 미리보기 + Equip.

## [2026-12-01 17:45] [step] Pregnancy label, push copy, title badge screen

- **생성/수정된 파일**
  - `lib/features/recipe/models/dietary_flags.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/auth/views/title_badge_screen.dart`
  - `lib/features/auth/views/title_badge_unlock_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Pregnancy 라벨 뒤 `*` 제거 (면책은 Learn more / detail 문구로).
  - Push subtitle에서 `(off by default)` 삭제.
  - Title badge: drawer 전체 나열 → 한 줄 + `TitleBadgeScreen`에서 장착.

## [2026-12-01 17:20] [step] Unified push toggle, dietary guide placement, suggestion hook

- **생성/수정된 파일**
  - `lib/features/auth/models/user_model.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/models/dietary_flags.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Settings 푸시: messages/follows → **Push notifications** 하나 (둘 다 동시 ON/OFF).
  - Dietary 가이드를 Settings drawer에서 제거 → Explore/상세 Learn more만.
  - Explore 칩을 `ExploreDietarySuggestions.forUser`로 분리 (이후 취향 개인화 자리).

## [2026-12-01 14:40] [step] Dietary search filters + legal guide

- **생성/수정된 파일**
  - `lib/features/recipe/models/dietary_flags.dart`
  - `lib/features/recipe/views/dietary_guide_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Explore: dietary 필터 칩(AND) + 텍스트 검색에 태그 동의어 연동.
  - Settings / Learn more → 태그 의미 설명 + 강한 면책(알레르기·의료·임신 비보장).
  - 작성·상세·Explore에 공통 disclaimer 문구.

## [2026-12-01 14:35] [step] Prep/cook time, difficulty, dietary flags

- **생성/수정된 파일**
  - `lib/features/recipe/models/dietary_flags.dart`
  - `lib/features/recipe/models/recipe_model.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - `prepTimeMinutes` / `cookTimeMinutes` / `difficulty` (easy·medium·hard).
  - `dietaryFlags` + 숨은 `systemTags` — 재료 키워드로 자동 감지 (추정, 의료 보장 아님).
  - 작성·상세 화면에 표시.

## [2026-11-30 14:45] [step] Digest notifications (bundle messages & follows)

- **생성/수정된 파일**
  - `lib/features/notifications/models/app_notification.dart`
  - `lib/features/notifications/services/notification_service.dart`
  - `lib/features/notifications/views/notifications_screen.dart`
  - `firestore.rules`
  - `functions/index.js`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 메시지 → 고정 `digest_messages` 한 줄, 팔로우 → `digest_follows` 한 줄로 묶음.
  - 푸시도 collapseKey로 타입당 배너 하나 갱신. Rules 재Publish + functions 재deploy.

## [2026-11-30 14:30] [step] FCM opt-in push, chat badge polish, My Log header

- **생성/수정된 파일**
  - `lib/features/notifications/services/push_messaging_service.dart`
  - `lib/features/auth/models/user_model.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/main.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/messages/views/messages_screen.dart`
  - `android/app/src/main/AndroidManifest.xml`
  - `functions/index.js` + `functions/package.json`
  - `firebase.json`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - FCM 토큰 저장 + Settings에서 **Push: messages / follows** (기본 OFF).
  - Cloud Function이 알림 문서 생성 시 FCM 발송 (`firebase deploy --only functions`).
  - Messages 탭·목록 미읽음 뱃지 정리, My Log 프로필 헤더(아바타·@닉·칭호).

## [2026-11-25 16:00] [step] In-app notifications inbox

- **생성/수정된 파일**
  - `lib/features/notifications/models/app_notification.dart`
  - `lib/features/notifications/services/notification_service.dart`
  - `lib/features/notifications/views/notifications_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/messages/services/message_service.dart`
  - `lib/features/cooking_mode/views/cooking_mode_screen.dart`
  - `lib/features/recipe/views/rate_recipe_screen.dart`
  - `firestore.rules`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - AppBar 벨 → 알림 목록 + 미읽음 뱃지.
  - 종류: 팔로우 / 메시지 / 별점 대기. 탭하면 프로필·채팅·별점 화면.
  - `users/{uid}/notifications` — rules Publish 필요.

## [2026-11-25 15:00] [step] Followers / Following bars on My Log

- **생성/수정된 파일**
  - `lib/features/auth/models/user_model.dart`
  - `lib/features/auth/services/user_service.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/recipe/views/follow_list_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `firestore.rules`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - `followerUids` + Follow 시 양쪽 문서 트랜잭션 갱신.
  - My Log / Cook profile 상단 **Followers | Following** 바 → 목록 화면.
  - Rules: 타인 문서의 `followerUids`에 자기 uid만 add/remove 허용 — **Publish 필요**.

## [2026-11-25 14:00] [step] Explore exclude self, seed fix, inspire, edit

- **생성/수정된 파일**
  - `lib/features/recipe/services/recipe_service.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Explore(+검색): 내 `authorId` 글 제외.
  - 시드: `seed_mock-…` 고정 id; 예전 샘플 중복은 시작 시 cleanup.
  - 남의 글 **Cook your version** → 작성 폼 프리필 + `parentRecipeId`.
  - 내 글 상세 **Edit** → 같은 문서 업데이트.

## [2026-11-25 12:55] [step] Remove one-tap Remix button

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 상세 AppBar **Remix** 원클릭 복사 제거. (참고 레시피는 나중에 작성 플로우로)

## [2026-11-25 12:40] [step] Author can delete own recipe posts

- **생성/수정된 파일**
  - `lib/features/recipe/services/recipe_service.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 상세에서 **작성자만** 휴지통 → 확인 후 Firestore `recipes` 문서 삭제.
  - 작성자만 삭제 가능.

## [2026-11-04 15:55] [fix] Deactivate reauthenticates before Auth delete

- **생성/수정된 파일**
  - `lib/features/auth/services/auth_service.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - Firebase는 최근 로그인 없이 `user.delete()`를 막음 → Deactivate 시 Google 재인증 후 삭제.
  - 삭제 성공 후 불필요한 `signOut` 실패로 SnackBar 뜨던 경우도 정리.

## [2026-11-04 10:30] [step] Deactivate delete, Sign-in→signup, unique usernames

- **생성/수정된 파일**
  - `lib/features/auth/services/auth_service.dart`
  - `lib/features/auth/services/user_service.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/auth/views/auth_gate.dart`
  - `lib/features/auth/views/login_screen.dart`
  - `lib/features/auth/views/onboarding_screen.dart`
  - `lib/features/auth/models/user_model.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `firestore.rules`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - **Deactivate** → `users` + `usernames` 삭제 후 Auth `user.delete()` (실패 시에도 프로필 지우고 로그아웃).
  - **Sign in**인데 Firestore 프로필/닉네임 없으면 → 온보딩(가입)으로 이동. 게스트도 닉네임 온보딩.
  - 닉네임 고유: `usernames/{handle}` 트랜잭션 예약. 3–20자 영문·숫자·`_`.
  - **Firestore Rules에 `usernames` 추가 — Console에 다시 Publish 필요.**

## [2026-11-02 14:45] [step] Persist chat messages in Firestore

- **생성/수정된 파일**
  - `lib/features/messages/services/message_service.dart`
  - `lib/features/messages/views/messages_screen.dart`
  - `firestore.rules`
  - `CHANGELOG.md`
- **핵심 변경**
  - 메시지를 `chats/{id}/messages`에 저장. 앱 재실행·다른 기기(같은 계정)에서도 유지.
  - Messages 탭은 Firestore inbox 스트림. 상대 프로필 Message로 대화 시작.
  - Rules에 `chats` 참가자 읽기/쓰기 추가 — Console에 다시 Publish 필요.

## [2026-11-02 14:30] [step] Cook profile, chat send, auth errors

- **생성/수정된 파일**
  - `lib/features/recipe/views/cook_profile_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/messages/views/messages_screen.dart`
  - `lib/features/auth/views/login_screen.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - `@username` 탭 → Cook profile (글 그리드, Follow, Message).
  - 채팅 화면에 입력창 + Send (기기 세션 로컬).
  - Guest/Sign up 실패 시 Anonymous·Google 미활성 안내 문구.

## [2026-10-30 12:45] [step] Servings, remix, messages shell

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_model.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/messages/views/messages_screen.dart`
  - `firestore.rules`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 상세 Servings +/- 로 재료량 비율 조절. 작성 시 base servings 저장.
  - Remix 버튼으로 내 글 복사 + 원글 remixCount 증가 (rules에 remixCount 허용 추가).
  - Messages 탭 로컬 미리보기 스레드 UI.

## [2026-10-20 10:20] [step] Storage, Friends, titles, awaiting, rules

- **생성/수정된 파일**
  - `lib/features/recipe/services/storage_service.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `lib/features/recipe/views/rate_recipe_screen.dart`
  - `lib/features/recipe/views/pending_ratings_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/cooking_mode/views/cooking_mode_screen.dart`
  - `lib/features/auth/models/user_model.dart`
  - `lib/features/auth/services/user_service.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/debug/views/debug_hub_screen.dart`
  - `firestore.rules`
  - `storage.rules`
  - `firebase.json`
  - `pubspec.yaml`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 레시피/프로필 사진을 Firebase Storage에 업로드 후 URL 저장.
  - awaiting 별점을 `users.pendingRatingIds`에 계정 단위로 저장.
  - Friends는 `followingUids` 필터. Detail에서 Follow/Following.
  - 칭호는 가입 시 비어 있고, 첫 글·첫 별점·첫 팔로우·3회 요리로 해금.
  - recipes/users/Storage 규칙 강화 (작성자 쓰기, 별점 필드만 타인 수정).

## [2026-10-08 14:00] [step] Persist user profile in Firestore

- **생성/수정된 파일**
  - `lib/features/auth/models/user_model.dart`
  - `lib/features/auth/services/user_service.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/auth/views/auth_gate.dart`
  - `lib/features/auth/views/onboarding_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/debug/views/debug_hub_screen.dart`
  - `firestore.rules`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 로그인 시 `users/{uid}`를 읽고, 없으면 기본 프로필을 만듦.
  - 닉네임·단위·식단·칭호·프로필 사진 경로 변경은 그 문서에 저장. 실패 시 SnackBar 후 되돌림.
  - `users` 규칙은 본인 uid만 read/write. Console에 다시 Publish해야 함.

## [2026-10-08 11:30] [step] Firestore recipe CRUD

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_model.dart`
  - `lib/features/recipe/services/recipe_service.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `lib/features/recipe/views/rate_recipe_screen.dart`
  - `lib/features/cooking_mode/views/cooking_mode_screen.dart`
  - `firestore.rules`
  - `firebase.json`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - `recipes` 컬렉션 스트림으로 Friends/Explore 피드. 문서 id는 Firestore auto-id.
  - 작성 시 Firebase uid를 `authorId`로 저장. My Log는 그 uid만 조회. 시드 샘플은 남의 글.
  - 별점은 `updateRecipeRating`. 실패 시 SnackBar, Mock에는 쓰지 않음. awaiting 큐는 로컬 유지.
  - 스트림 실패 시 Mock 피드 폴백. 개발용 rules는 로그인 사용자 read/write.

## [2026-09-18 15:10] [feedback] Rate after Done cooking + 0-star skip

- **생성/수정된 파일**
  - `lib/features/cooking_mode/views/cooking_mode_screen.dart`
  - `lib/features/recipe/views/rate_recipe_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - **Done cooking** → 바로 Rate this cook (상세 스크롤 프롬프트 제거).
  - Rate 기본 별점 0. 0점+빈 코멘트 Submit 시 awaiting 큐에 유지.

## [2026-09-18 14:30] [feedback] Unlock / debug hub / My Log grid / pending ratings

- **생성/수정된 파일**
  - `lib/features/auth/views/title_badge_unlock_screen.dart`
  - `lib/features/debug/views/debug_hub_screen.dart`
  - `lib/features/recipe/views/pending_ratings_screen.dart`
  - `lib/features/recipe/views/rate_recipe_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/models/recipe_model.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Title badge 해금 축하 화면 (`TitleBadgeUnlockScreen`).
  - 피드 왼쪽 아래 Debug FAB → 전체 화면 네비 + 칭호/pending 데모.
  - My Log: Explore와 같은 사진-only 3열 그리드 (Awaiting 제거).
  - Awaiting ratings → Settings 목록 → `RateRecipeScreen`(별점 + 선택 ~20단어 코멘트 → `RecipeModel`).
  - Detail: 스크롤 끝 + 미평가(pending)일 때만 Rate 화면 표시.

## [2026-09-18 14:00] [feedback] Create form trim + title badges + auto #

- **생성/수정된 파일**
  - `lib/features/auth/models/user_model.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Create에서 username / title badge / rating 입력 제거 (저장 시 UserProvider 자동 적용).
  - Hashtag 입력: 띄어쓰기마다 다음 태그에 `#` 자동.
  - `UserModel.titleBadges` + `equippedTitle` 설정 드로어에서 장착 선택.

## [2026-09-18 13:45] [feedback] Detail layout + create form + hashtag spaces

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_model.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 해시태그 표시 `#a #b` (태그 사이 공백 1칸).
  - Detail: `@username` 왼쪽 / 칭호 오른쪽, 다음 줄 별점, 설명 아래 해시태그. Cook note UI 제거.
  - Create form을 Detail 필드 순서에 맞게 재구성 (cover→title→time/category→user/title→rating→desc→hashtags→ingredients→steps).

## [2026-09-18 11:36] [feedback] Taller home feed photos

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 홈 피드 카드 사진 높이 220 → **280**.

## [2026-09-18 11:35] [feedback] Feed More/hashtag layout

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/models/recipe_model.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - `@username`을 별점 행에서 오른쪽 끝으로 고정.
  - 해시태그 띄어쓰기 제거 (`#a#b`), More와 함께 펼침. More는 설명 2번째 줄 우측.

## [2026-09-18 11:30] [feedback] Feed cards, hashtags, username, deactivate

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_model.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `lib/features/auth/models/user_model.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `lib/features/auth/views/onboarding_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - `recommendationTags` → `hashtags`, 온보딩 Nickname → **Username**, 게시물 `@username` 표시.
  - 홈 카드: 별점|username, 설명 2줄+More, 다음 줄 `#tags`, 사진 더 길게. Explore는 사진만.
  - 설정 endDrawer에 **Deactivate account**(mock 로그아웃) 추가.

## [2026-09-17 13:40] [feedback] Explore search field

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Explore(돋보기) 탭 상단에 검색창 추가. 제목·작성자·카테고리·태그 필터.

## [2026-09-15 12:55] [feedback] Settings drawer, chat icon, utensil loading

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 설정: 하단 시트 → **오른쪽 endDrawer**. Profile photo / Profile & units / Sign out.
  - Messages 아이콘: 종이비행기 → **말풍선**.
  - Friends·Explore: 당겨서 새로고침 + 하단 로드 시 **포크·나이프(`Icons.restaurant`)** 스피너.

## [2026-09-15 12:45] [feedback] Home tab left + centered title

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 하단 탭 순서: Friends(집) → Explore → Messages → My Log.
  - AppBar `JUBU` 가운데 정렬 (`centerTitle` + leading spacer).

## [2026-09-15 12:40] [feedback] Bottom icon tabs + Messages

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - TabBar를 AppBar 아래에서 **하단**으로 이동.
  - Messages 탭 추가 (플레이스홀더).
  - 탭 라벨 → 아이콘: Explore=돋보기, Friends=집, Messages=종이비행기, My Log=원형 프로필.

## [2026-09-15 11:20] Sync firebase_options to new google-services.json

- **생성/수정된 파일**
  - `lib/firebase_options.dart`
  - `CHANGELOG.md`
- **핵심 변경**
  - 새 `google-services.json` 기준으로 iOS/macOS `iosClientId`·`iosBundleId`(`com.chulminator.jubu`) 동기화.
  - Android `appId`/`package`는 이미 일치. Web client ID(`…3mlsuhr…`)는 유지.
  - 참고: json에 아직 Android OAuth(`client_type: 1`) 없음 → SHA-1 등록 후 재다운로드 필요.

## [2026-09-10 16:25] Firebase Android package sync

- **생성/수정된 파일**
  - `android/settings.gradle.kts` (google-services 4.5.0)
  - `android/build.gradle.kts` (중복 plugins 제거)
  - `lib/firebase_options.dart` (새 Android appId)
  - `android/app/src/main/kotlin/com/chulminator/jubu/MainActivity.kt`
  - `CHANGELOG.md`
- **핵심 변경**
  - Google services 플러그인은 원래 app 모듈에 이미 적용됨. Flutter에서는 Firebase BoM을 app/build.gradle에 넣지 않음 (pubspec FlutterFire가 담당).
  - `com.chulminator.jubu` 패키지와 `firebase_options` / MainActivity 정렬.
  - Google Sign-In은 여전히 SHA-1 등록 후 `client_type: 1`이 json에 생겨야 함.

## [2026-09-10 10:55] [docs] Android Google Sign-In SHA-1

- **생성/수정된 파일**
  - `lib/features/auth/views/login_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Android `sign_in_failed` / administrators 오류 안내 메시지 추가.
  - 매뉴얼에 이 PC debug SHA-1 및 `google-services.json`에 Android OAuth(`client_type: 1`) 필요 조건 명시.

## [2026-09-09 14:55] [feedback]

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/auth/views/login_screen.dart`
  - `lib/features/auth/services/auth_service.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Friends 카드 고정 높이(280) 제거 → bottom overflow 수정.
  - 로그인: **Sign in** / **Sign up** / **Proceed without it** (Sign up만 온보딩).
  - AppBar 톱니바퀴 설정 시트: Profile & units, Sign out.

## [2026-09-09 12:20] [feedback]

- **생성/수정된 파일**
  - `lib/features/auth/views/login_screen.dart`
  - `lib/features/auth/services/auth_service.dart`
  - `lib/features/auth/views/onboarding_screen.dart`
  - `lib/features/auth/providers/user_provider.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 로그인·온보딩 UI 영어화, 글로벌 타깃 카피로 변경 (한국/한인 특화 문구 제거).
  - Web Google 로그인: `signInWithPopup` 사용, `origin_mismatch` 시 안내 메시지 + 고정 포트 `7357` 문서화.
  - 기본 닉네임 `나` → `Chef`, 단위 카드 설명 중립화.

## [2026-09-09 12:10] fix: white screen on web auth

- **생성/수정된 파일**
  - `lib/features/auth/services/auth_service.dart`
  - `lib/features/auth/views/auth_gate.dart`
  - `web/index.html`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Chrome/web에서 `GoogleSignIn` Client ID 미설정으로 AuthService 생성 시 크래시 → 흰 화면이던 문제 수정 (`clientId` + meta 태그, lazy 초기화).
  - `AuthGate`가 `waiting`에 갇히지 않도록 로그인 화면으로 폴백.

## [2026-09-08 17:50] Step 10

- **생성/수정된 파일**
  - `lib/features/auth/services/auth_service.dart` (신규)
  - `lib/features/auth/views/login_screen.dart` (신규)
  - `lib/features/auth/views/auth_gate.dart` (신규)
  - `lib/main.dart`
  - `lib/features/auth/views/onboarding_screen.dart`
  - `pubspec.yaml` (`google_sign_in`)
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Firebase Auth `AuthService`(Google / 익명 / 로그아웃, `authStateChanges`) 추가.
  - `LoginScreen` + `AuthGate`로 비로그인→로그인, 신규→온보딩, 기존/게스트→피드 분기.
  - `main`에서 `Firebase.initializeApp` 후 `AuthGate`를 home으로 설정.

## [2026-09-08 17:40] Auth entry

- **생성/수정된 파일**
  - `lib/features/auth/views/auth_entry_screen.dart` (신규)
  - `lib/main.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - 앱 시작 화면을 Sign in / Sign up 선택(`AuthEntryScreen`)으로 변경.
  - Sign in → Mock으로 바로 피드, Sign up → 온보딩(프로필·단위·식단) 후 피드.
  - 실제 Firebase/Google Auth는 아직 연동하지 않음.

## [2026-09-08 15:45] Step 9

- **생성/수정된 파일**
  - `lib/features/auth/models/user_model.dart` (신규)
  - `lib/features/auth/providers/user_provider.dart` (신규)
  - `lib/features/auth/views/onboarding_screen.dart` (신규)
  - `lib/main.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - `UserModel` / `UserProvider`(인메모리)와 온보딩 화면(닉네임·Metric/Imperial·선호 식단) 추가.
  - `main`에 `ChangeNotifierProvider` 주입, 시작 화면을 온보딩으로 변경.
  - 상세 화면은 로컬 `isImperial` 토글 대신 `UserProvider.preferImperial` + `UnitConverter`로 전역 반영.
  - 피드 AppBar 프로필 아이콘으로 온보딩(설정) 재진입 가능.

## [2026-09-04 13:02] [docs]

- **생성/수정된 파일**
  - `PROJECT_MANUAL.md` (전면 갱신)
  - `CHANGELOG.md` (수정)
- **핵심 변경**
  - 매뉴얼을 현재 구현 상태(피드·상세 세로 스크롤·요리 모드·별점 대기·작성 폼·영문 UI·다중 태그·갤러리) 기준으로 다시 작성.
  - 오래된 Hello World / substitutions / 좌우 탭 상세 / 카테고리 칩 안내 제거.

## [2026-09-04 12:44] [feedback]

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Detail screen: removed Overview / Ingredients / Steps tabs and horizontal PageView.
  - Single vertical `ListView` column: cover → meta → cook note → ingredients → steps → rating (if pending).

## [2026-09-04 12:34] [feedback]

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_model.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Category: text field only (suggested chips removed).
  - Tags: `recommendationTags` (List) via comma-separated TextEditingController.
  - Removed Optional cover URL section.
  - Feed cards show photo + title again, plus rating, tags, author, author title.

## [2026-09-04 12:03] [feedback]

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_model.dart`
  - `lib/features/recipe/services/mock_recipe_service.dart`
  - `lib/features/recipe/views/create_recipe_screen.dart`
  - `lib/features/recipe/views/recipe_detail_screen.dart`
  - `lib/features/recipe/views/recipe_feed_screen.dart`
  - `lib/features/cooking_mode/views/cooking_mode_screen.dart`
  - `android/app/src/main/AndroidManifest.xml`
  - `pubspec.yaml` (`image_picker`)
  - `PROJECT_MANUAL.md`
  - `CHANGELOG.md`
- **핵심 변경**
  - Create form: category chips + custom text, gallery cover pick, substitutions removed, optional fields folded, optional step photos.
  - Detail: horizontal PageView (Overview / Ingredients / Steps / Rate when pending).
  - After Cooking Mode complete → pending rating queue; rate from Rate page or My Log.
  - Feed cards show only rating, tag, author, author title. All in-app UI strings in English.

## [2026-09-03 15:51] Step 8

- **생성/수정된 파일**
  - `lib/features/recipe/views/create_recipe_screen.dart` (생성)
  - `lib/features/recipe/views/recipe_feed_screen.dart` (수정)
  - `lib/features/recipe/services/mock_recipe_service.dart` (수정)
  - `PROJECT_MANUAL.md` (수정)
  - `CHANGELOG.md` (수정)
- **핵심 로직 요약**
  - `CreateRecipeScreen`: 기본 정보, 동적 재료/단계 행, 만족도 슬라이더, 추천 태그, 실전 메모 폼. 저장 시 `authorId: current_user_me`, `authorName: 나`.
  - `MockRecipeService.addRecipe`로 메모리 리스트 맨 앞에 삽입.
  - 피드 FAB에서 작성 화면으로 이동하고, pop 후 `setState`로 Explore/My Log 갱신.

## [2026-09-03 14:34] TASK-011 (Step 7)

- **생성/수정된 파일**
  - `lib/features/cooking_mode/views/cooking_mode_screen.dart` (생성)
  - `lib/features/recipe/views/recipe_detail_screen.dart` (수정)
  - `PROJECT_MANUAL.md` (수정)
  - `CHANGELOG.md` (수정)
- **핵심 로직 요약**
  - `CookingModeScreen`: PageView로 단계 스와이프, `AppTextStyles.cookingMode` 대형 지침, `Timer.periodic` 기반 시작/일시정지/리셋 타이머.
  - 상단 제목 + Step n/N + 닫기(X). 하단 이전/다음, 마지막은 요리 완료 → 다이얼로그 후 pop.
  - 상세 화면「요리 모드 시작」에서 `Navigator.push`로 연결. wakelock 등 외부 패키지 없음.

## [2026-09-03 13:36] TASK-010 (Step 6-2)

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_detail_screen.dart` (수정)
  - `PROJECT_MANUAL.md` (수정)
  - `CHANGELOG.md` (수정)
- **핵심 로직 요약**
  - 상세 화면을 StatefulWidget으로 바꾸고 `isImperial`(기본 `false`, Metric) 상태 변수로 사용자 단위 선호를 흉내 냄.
  - 재료는 원본을 그대로 찍지 않고 항상 `UnitConverter.convert` + `formatAmount`를 통과. Imperial: g→oz, ml→cup. Metric: oz→g, cup→ml. tbsp/tsp는 유지.
  - AppBar 작은 아이콘으로 `isImperial` 토글해 즉시 검증 가능 (프로필 연동 전 테스트용).

## [2026-09-03 13:19] TASK-009 (PROJECT_SPEC sync)

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_model.dart` (수정)
  - `lib/features/recipe/services/mock_recipe_service.dart` (수정)
  - `lib/features/recipe/views/recipe_detail_screen.dart` (수정)
  - `lib/features/recipe/views/recipe_feed_screen.dart` (수정)
  - `PROJECT_MANUAL.md` (수정)
  - `CHANGELOG.md` (수정)
- **핵심 로직 요약**
  - `RecipeModel`을 PROJECT_SPEC §5에 맞춤: `authorId` 추가, `baseServings` 제거, `satisfactionScore` 기본 5.0, `recommendationTag` 기본 `microwave only!`.
  - Mock: 두부조림 `authorId: current_user_me`, 나머지 타인 ID. `getMyRecipes()` 헬퍼 추가.
  - 상세: 수동 토글 없음. `isImperial = false` 플레이스홀더 + `UnitConverter` 자동 렌더. 요리 평가 카드·Step 좌측 정렬 유지.
  - 피드: Explore / Friends / **My Log** 3탭 + 작성용 FAB(+), onPressed 빈 람다.

## [2026-09-03 12:04] TASK-008 (Step 6-1)

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_model.dart` (수정)
  - `lib/features/recipe/services/mock_recipe_service.dart` (수정)
  - `lib/features/recipe/views/recipe_detail_screen.dart` (수정)
  - `lib/features/recipe/views/recipe_feed_screen.dart` (수정)
  - `PROJECT_MANUAL.md` (수정)
  - `CHANGELOG.md` (수정)
- **핵심 로직 요약**
  - `RecipeModel`에 `satisfactionScore`(별점), `recommendationTag`(추천 문구), `cookNote`(실전 후기, 선택) 추가.
  - Mock 3개에 현실적인 값 채움. 미역국은 `cookNote` 없음.
  - 상세 화면: Metric/Imperial 토글 제거, 재료는 원본 단위로 표시. Steps는 원형 숫자 뱃지 + 설명을 한 줄 왼쪽 정렬.
  - 상세·피드(Explore 별점, Friends 별점+칩+메모)에 읽기 전용 요리 노트 카드 표시.

## [2026-09-03 10:51] TASK-007 (Step 6)

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_detail_screen.dart` (생성)
  - `lib/features/recipe/views/recipe_feed_screen.dart` (수정)
  - `PROJECT_MANUAL.md` (수정)
  - `CHANGELOG.md` (수정)
- **핵심 로직 요약**
  - `RecipeDetailScreen`: `Metric / Imperial` `SegmentedButton` 토글에 따라 Ingredients의 g/oz, ml/cup 값을 `UnitConverter`로 변환하고 `formatAmount`로 표시.
  - `substitutions` 또는 `storeTip`이 있는 재료는 Ingredients 아래에 노란 💡 팁 박스를 표시.
  - Steps를 단계별로 나열하고, 하단 고정 액션 바에 `요리 모드 시작` 버튼(동작은 빈 람다).
  - 피드의 카드 `onTap`에서 `Navigator.push`로 해당 `RecipeModel`을 상세 화면으로 전달.


## [2026-09-02 16:28] TASK-006 (Step 5)

- **생성/수정된 파일**
  - `lib/features/recipe/views/recipe_feed_screen.dart` (생성)
  - `lib/main.dart` (수정)
  - `PROJECT_MANUAL.md` (수정)
  - `CHANGELOG.md` (수정)
- **핵심 로직 요약**
  - `RecipeFeedScreen`: `DefaultTabController`로 Explore(2열 `GridView`, 사진·제목·조리시간) / Friends(1열 와이드 카드, 작성자·칭호·소개·마트 팁·큰 사진).
  - Mock 데이터 직접 바인딩. 카드 `onTap`은 빈 람다. Provider/비동기 없음.
  - `MainApp` home을 피드로 교체하고 `ThemeData`에 `AppColors.primary` 등 적용. AppBar에 검색/알림 더미 아이콘.

## [2026-09-02 14:34] TASK-005 (Step 4)

- **생성/수정된 파일**
  - `lib/features/recipe/services/mock_recipe_service.dart` (생성)
  - `PROJECT_MANUAL.md` (수정)
  - `CHANGELOG.md` (수정)
- **핵심 로직 요약**
  - `MockRecipeService.getRecipes()`가 동기 `List<RecipeModel>` 3개를 반환. Future/Stream/Firebase 없음.
  - 샘플: 매콤 두부조림(철민, K-반찬 장인, 고춧가루 대체), 김치 베이컨 파스타(Emily, 퓨전 연금술사, 생크림 대체), 소고기 미역국(Alex, 칭호 없음, 국간장 대체).
  - 이미지 URL은 Unsplash 플레이스홀더.

## [2026-09-02 14:18] TASK-004 (Step 3)

- **생성/수정된 파일**
  - `lib/core/utils/unit_converter.dart` (생성)
  - `PROJECT_MANUAL.md` (수정)
  - `CHANGELOG.md` (수정)
- **핵심 로직 요약**
  - 순수 Dart `UnitConverter`: g↔oz (`± 28.3495`), ml↔cup (미국 법정 cup `± 240.0`).
  - `formatAmount`로 소수 최대 2자리·불필요 0 제거. tbsp/tsp는 변환하지 않음. `scaleForServings`·UI 없음.

## [2026-09-02 12:38] TASK-003 (Step 2)

- **생성/수정된 파일**
  - `lib/features/recipe/models/recipe_model.dart` (생성)
  - `PROJECT_MANUAL.md` (수정)
  - `CHANGELOG.md` (수정)
- **핵심 로직 요약**
  - 순수 Dart 모델 3개와 생성자만 추가. UI / Provider / Firestore `toMap`·`fromMap` 없음.
  - `Ingredient`: name, amount, unit, substitutions(현지 대체재 목록), storeTip(마트 코너, 선택).
  - `RecipeStep`: stepNumber, instruction, timerMinutes(선택).
  - `RecipeModel`: id, title, description, authorName, authorTitle(칭호, 선택), imageUrl, category, baseServings, cookingTimeMinutes, ingredients, steps, parentRecipeId(리믹스 원본, 선택), remixCount, createdAt.

## [2026-09-02 12:15] TASK-002 (Step 1)

- **생성/수정된 파일**
  - `lib/core/constants/app_colors.dart` (생성)
  - `lib/core/constants/app_text_styles.dart` (생성)
  - `lib/core/utils/.gitkeep` (생성)
  - `lib/core/widgets/.gitkeep` (생성)
  - `lib/features/auth/.gitkeep` (생성)
  - `lib/features/recipe/.gitkeep` (생성)
  - `lib/features/cooking_mode/.gitkeep` (생성)
  - `PROJECT_MANUAL.md` (수정)
  - `CHANGELOG.md` (수정)
- **폴더 구조**
  - `lib/core/constants/`, `lib/core/utils/`, `lib/core/widgets/`
  - `lib/features/auth/`, `lib/features/recipe/`, `lib/features/cooking_mode/`
- **핵심 로직 요약**
  - Feature-First 빈 디렉터리를 만들고, git이 빈 폴더를 추적하도록 `.gitkeep`을 둠.
  - `AppColors`: primary 웜 오렌지(`#E85D04`), secondary 허브 그린, 카드/배경 뉴트럴 크림, 대체재 강조 앰버.
  - `AppTextStyles`: title / subtitle / body / bodySmall / cookingMode(32pt) 정의.
  - 화면(Screen) 및 `main.dart`는 변경하지 않음.

## [2026-09-02 12:05] TASK-001

- **생성/수정된 파일**
  - `PROJECT_MANUAL.md` (생성)
  - `CHANGELOG.md` (생성)
- **핵심 로직 요약**
  - 앱 개요와 앞으로 채울 기능 테스트 목차만 있는 매뉴얼 뼈대를 추가함.
  - 이후 작업을 쌓아 적을 변경 이력 헤더 템플릿을 추가함.
  - 앱 기능 코드는 변경하지 않음.
