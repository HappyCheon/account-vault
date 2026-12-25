# 🔐 내 계정·비밀번호 보관함

행복천 님의 개인 계정·비밀번호 보관함 웹앱입니다.
**순수 HTML5 · CSS3 · 바닐라 JS 한 파일**이고, 외부 라이브러리·폰트·CDN이 없습니다.

- 앱 주소: **https://happycheon.github.io/account-vault/**
- 저장소: https://github.com/HappyCheon/account-vault (공개)

## 쓰는 순서

1. **Supabase 로그인** — `cbsk1126@gmail.com`(미리 채워져 있음) + 로그인 비밀번호
2. **잠금 번호 만들기(처음 한 번만)** — 숫자 6자리 두 번 입력
   - 이후부터는 **숫자 6자리 잠금 번호**를 입력해 열면 됩니다.
3. **보관함** — 검색·분류 칩·계정 카드(아이디/비밀번호 복사, 👁 보기, 수정, 삭제)
   - `＋ 새 계정 추가`: 사이트 이름, 주소, 아이디, 비밀번호(🎲 안전한 비밀번호 생성), 분류, 메모
   - `⬇️ 내보내기`: 비밀번호를 평문으로 담은 JSON 백업 파일
   - `⬆️ 불러오기`: 내보낸 JSON을 지금 잠금 번호로 다시 암호화해 저장(이미 있는 사이트+아이디는 건너뜀)
   - `🔒 잠금`: 잠금 번호를 다시 묻습니다(메모리의 잠금 번호·복호화 값 삭제)
   - `🚪 로그아웃`: Supabase 세션까지 끝냄

> ⚠️ **잠금 번호는 어디에도 저장되지 않습니다.** 잊어버리면 복구할 수 없으니 꼭 기억해 주세요.
> 잠금 번호는 소문자 영문·특수문자 없이 **숫자 6자리**입니다.

## 암호화 방식

- 잠금 번호(숫자 6자리) → **PBKDF2-SHA256 · 310,000회 · 무작위 16바이트 salt** → **AES-GCM 256키**
- 계정 비밀번호는 브라우저에서만 암호화하고, DB에는 아래 형식의 문자열만 저장합니다.
  ```
  v1$pbkdf2-sha256$<반복수>$<salt(base64)>$<iv(base64)>$<ciphertext(base64)>
  ```
  (계정마다 무작위 salt 16바이트 + AES-GCM iv 12바이트. salt는 항목마다 따로 생성)
- 처음 만든 잠금 번호가 맞는지 확인하기 위해, 알려진 문자열을 같은 방식으로 암호화한 **검증용 암호문(verifier)** 만 `account_vault_meta` 1행에 둡니다.
- 잠금 번호·파생 키·복호화한 비밀번호는 **JS 메모리에만** 두고 잠금·로그아웃·새로고침 때 지웁니다.
- 페이지에는 **anon(공개) 키만** 들어 있습니다. `service_role`(비밀) 키는 절대 넣지 않습니다.

## Supabase

- 프로젝트: `mokgumeong-pos-test` — `https://bvfvmzrhneusucviacpc.supabase.co`
- 테이블
  - `public.account_vault` — id, site_name, site_url, login_id, encrypted_password, category, memo, created_at, updated_at
  - `public.account_vault_meta` — id(`master`), verifier, kdf, iterations, created_at, updated_at (1행)
- **RLS**: `authenticated` 이면서 `(auth.jwt() ->> 'email') = 'cbsk1126@gmail.com'` 인 요청만 SELECT/INSERT/UPDATE/DELETE 허용.
  `anon` 은 테이블 권한 자체를 회수(401). 다른 계정(`cjsk1126@gmail.com`)은 0행만 보이고 쓰기는 RLS로 거부(403).
- 스키마·정책·트리거 전체 SQL: [`supabase/schema.sql`](supabase/schema.sql)
- 로그인 계정 `cbsk1126@gmail.com` 은 이미 만들어져 있고(회원가입 꺼짐), 비밀번호는 앱의 vault 로그인(`happycheon.github.io`)에 저장돼 있습니다.

## 파일 구성

```
index.html              화면·스타일·동작 전부 (한 파일)
supabase/schema.sql     테이블 · RLS 정책 · 트리거 SQL
robots.txt              검색엔진 수집 거부
.nojekyll               GitHub Pages 그대로 올리기
README.md
```

## 배포

`main` 브랜치에 push하면 GitHub Pages(`https://happycheon.github.io/account-vault/`)에 반영됩니다.
저장소 **Settings → Pages → Build and deployment → Source**: `Deploy from a branch` · `main` · `/ (root)`.

## 백업 파일에 대해

`⬇️ 내보내기` 파일에는 모든 비밀번호가 **평문**으로 들어 있습니다. 안전한 곳에만 보관하고, 다 쓴 파일은 바로 지워 주세요. 메일·메신저로 보내지 마세요.
