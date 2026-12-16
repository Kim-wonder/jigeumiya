# 지금이야

유튜브 링크를 등록해 두면 정한 시각에 알람이 울리고, 알람에서 바로 그 영상으로 이어지는 iOS 알람 앱.

- 플랫폼: iOS 26 이상 (iPhone)
- 기술: Swift, SwiftUI, AlarmKit
- 기획 문서: 요구사항정의서 v1.1, AlarmKit PoC 실행 가이드 (Claude Docs)

## 저장소 구조

| 경로 | 내용 |
| --- | --- |
| `App/` | 앱 소스 코드 |
| `project.yml` | Xcode 프로젝트 설정 (XcodeGen) |
| `.github/workflows/ios-build.yml` | 코드를 올릴 때마다 클라우드 Mac에서 빌드 검사 |

Xcode 프로젝트 파일(`Jigeumiya.xcodeproj`)은 저장소에 없다. `project.yml`에서 만든다.

## 빌드 검사 결과 보기

저장소의 **Actions** 탭에서 확인한다. 초록 체크는 빌드 성공, 빨간 X는 실패다. 실패하면 해당 실행을 열어 오류 내용을 확인하거나 `build-log` 파일을 받는다.

## 집 Mac에서 iPhone에 설치하기 (무료 Apple 계정)

처음 한 번만:

1. App Store에서 **Xcode**를 설치하고 한 번 실행한다.
2. 터미널에서 Homebrew와 XcodeGen을 설치한다. Homebrew가 있으면 두 번째 줄만 실행한다.
   ```sh
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   brew install xcodegen
   ```
3. iPhone에서 **설정 → 개인정보 보호 및 보안 → 개발자 모드**를 켠다 (재시동 필요).

설치할 때마다:

1. 저장소를 받고 프로젝트를 만든다.
   ```sh
   git clone https://github.com/Kim-wonder/jigeumiya.git   # 처음만
   cd jigeumiya
   git pull
   xcodegen generate
   open Jigeumiya.xcodeproj
   ```
2. Xcode에서 **Jigeumiya 타깃 → Signing & Capabilities → Team**을 본인 Apple 계정(Personal Team)으로 고른다.
   - 번들 ID가 이미 쓰인다는 오류가 나면 `project.yml`의 `PRODUCT_BUNDLE_IDENTIFIER`를 바꾸고 다시 `xcodegen generate`.
3. iPhone을 연결하고 실행 대상으로 고른 뒤 **⌘R**.
4. 처음 한 번은 iPhone **설정 → 일반 → VPN 및 기기 관리**에서 개발자 앱을 신뢰한다.

무료 계정으로 설치한 앱은 7일 뒤 만료된다. 만료되면 위 "설치할 때마다"를 다시 하면 된다.
