# Evently Web3

Evently is an event platform with verifiable, non-transferable tickets on Solana Devnet. Organizers publish events and scan QR codes; guests sign in with email, prove ownership of a Phantom wallet, and receive a Token-2022 ticket linked to their registration.

The project includes a web app and a native SwiftUI iOS app. The iOS app supports Google sign-in, event discovery, tickets, and Phantom wallet flows; setup and device requirements are documented in [the iOS README](ios/README.md).

Русская версия находится [ниже](#русская-версия).

## Live demo

- Web app: [evently-events.miracl3rk.chatgpt.site](https://evently-events.miracl3rk.chatgpt.site/)
- API health: [evently-api-production-1056.up.railway.app/health](https://evently-api-production-1056.up.railway.app/health)
- RK1 coursework report: [read the full report](coursework/rk1/docs/report.md) · [weekly assignments and evidence](coursework/rk1/README.md)

The hosted version uses Solana Devnet. Connect Phantom in Devnet mode and use test SOL only.

## Why blockchain is used

Blockchain does not replace PostgreSQL. Event descriptions, users, capacity, waitlists, analytics and QR check-ins remain in the application database. Solana records the part that benefits from independent verification: issuance of a unique ticket, its mint address, owner wallet and transaction history.

Each ticket is a Token-2022 mint with a supply of one and the `NonTransferable` extension. The mint transaction contains an Evently memo with the event and registration IDs. Rails accepts the ticket only after it verifies the confirmed transaction, signer, memo, Token-2022 program owner, supply and owner token account through Solana JSON-RPC.

## Architecture

```text
React / Vinext PWA ──┐
                     ├──── Ruby on Rails API ─────── PostgreSQL
SwiftUI iOS app ─────┘              │
       │                            │ Solana JSON-RPC
       └── Phantom wallet ──────────┴─────────────→ Solana Devnet
                                                     │
                                         Non-transferable Token-2022
```

- **React/Vinext** renders the catalog, wallet connection, tickets, QR scanner and organizer tools.
- **SwiftUI** provides a native iPhone client with Google sign-in and Phantom deeplinks; it calls the same Rails API.
- **Phantom** owns the user key and signs challenges and mint transactions. Evently never receives a user private key.
- **Ruby on Rails** owns authentication, capacity, waitlists, registration, ticket verification and check-in rules.
- **PostgreSQL** stores normal product data and the Solana signature/mint references.
- **Solana Devnet** provides verifiable ticket issuance without real-money payments.

## Ticket flow

1. The user signs into Evently.
2. Phantom signs a short-lived server challenge. Rails verifies the Ed25519 signature and links the public wallet.
3. Rails atomically reserves capacity and creates a pending registration and QR ticket.
4. Phantom signs a transaction that creates a supply-one, non-transferable Token-2022 mint and embeds `evently:v1:<event_id>:<registration_id>` as a memo.
5. Rails verifies the confirmed Devnet transaction and marks the ticket `confirmed`.
6. The ticket page shows its QR code, wallet, mint and a Solana Explorer link.
7. At check-in, the organizer signs a ticket-specific memo transaction in Phantom. Rails verifies that receipt and the guest's on-chain ownership, then atomically changes the ticket from `active` to `used`. Duplicate entry is rejected and logged.

## Account registration

Guests can create an account from the header or while getting a ticket. The form checks name, email, an 8-character minimum password and matching confirmation; Rails repeats those checks and rejects duplicate addresses. The iOS app also supports Google sign-in using OAuth with PKCE and a verified Google ID token. After signing in from an event, the next step explains the Phantom transaction before issuing the ticket. Email ownership verification for password registration is not configured yet.

## Local setup

Requirements: Docker, Node.js `>=22.13`, Phantom Wallet configured for Devnet, and a small amount of Devnet SOL from a faucet for mint rent and fees.

```sh
cp .env.example .env
# replace JWT_SECRET in .env
docker compose up --build -d db api
npm install
npm run dev
```

- Web app: `http://localhost:5173`
- Rails API: `http://localhost:8000`
- API health: `http://localhost:8000/health`
- Solana RPC health: `http://localhost:8000/health/solana`
- PostgreSQL: `localhost:5544`

To create local-only visitor, organizer and admin accounts, run:

```sh
docker compose exec api bin/rails runner script/create_local_demo_accounts.rb
docker compose exec api cat tmp/demo_accounts.txt
```

The command generates fresh passwords and saves them in an ignored local file. It refuses to run in production.

The event catalog includes eight seeded events. Three original 3D covers live in `public/covers/`, with full-resolution artwork and generation notes in `artwork/covers/`. A new event gets a random cover from this collection unless the organizer selects or uploads another one; the saved cover stays fixed afterward.

The frontend uses `NEXT_PUBLIC_API_URL` and `NEXT_PUBLIC_SOLANA_RPC_URL`. Rails uses `DATABASE_URL`, `JWT_SECRET`, `CORS_ORIGINS` and `SOLANA_RPC_URL`. Production values belong in environment variables; no wallet private key is required.

## Verification

```sh
npm run lint
npm test
npm run build
sh ios/Tests/run.sh

cd backend
JWT_SECRET=test-secret RAILS_ENV=test bundle exec rails test
bundle exec rubocop
```

The Rails tests cover Phantom-compatible Ed25519 verification and the Solana ticket verifier. Frontend tests cover ticket capacity, cancellation and duplicate check-in rules.
The iOS checks compare its Solana transaction serialization and Phantom cryptography with known vectors. The app also builds for iOS Simulator in Xcode; a real Phantom wallet and funded Devnet account are needed to exercise the complete device flow.

## Main folders

- `app/` — Evently interface and PWA screens
- `ios/` — native SwiftUI client, Google sign-in, Phantom integration, and iOS checks
- `lib/api.ts` — Rails API client
- `lib/web3.ts` — Phantom and Token-2022 transaction code
- `backend/` — Rails API, PostgreSQL migrations and Solana services
- `backend/app/services/solana/` — JSON-RPC client and ticket verification
- `db/`, `drizzle/` — the original local/D1 schema retained for offline compatibility
- `SPEC.md` — product and business rules
- `coursework/rk1/` — reproducible Rust, Anchor, PDA and token labs, with real local-validator evidence and a separate public Devnet transaction analysis

## MVP boundaries

The MVP uses free tickets and Solana Devnet. It does not include crypto payments, a marketplace, a fungible token, DAO mechanics or DeFi features.

## Русская версия

Evently — платформа мероприятий с проверяемыми непередаваемыми билетами в Solana Devnet. Организатор создаёт событие и проверяет QR на входе, а гость входит по email, подтверждает Phantom-кошелёк и получает Token-2022 билет.

В репозитории есть веб-версия и [нативное приложение для iPhone](ios/README.md). В приложении доступны вход через Google, афиша, билеты и подключение Phantom.

### Онлайн-версия

- Сайт: [evently-events.miracl3rk.chatgpt.site](https://evently-events.miracl3rk.chatgpt.site/)
- Проверка API: [evently-api-production-1056.up.railway.app/health](https://evently-api-production-1056.up.railway.app/health)
- Отчёт РК1: [полный текст](coursework/rk1/docs/report.md) · [задания по неделям и доказательства](coursework/rk1/README.md)

Онлайн-версия работает в Solana Devnet. В Phantom нужно выбрать Devnet и использовать только тестовый SOL.

### Зачем здесь блокчейн

PostgreSQL остаётся основной базой продукта. В ней хранятся пользователи, события, вместимость, очередь, аналитика и check-in. В Solana записывается только проверяемая часть билета: выпуск уникального токена, адрес mint, кошелёк владельца и история транзакции.

Каждый билет имеет supply `1` и расширение `NonTransferable`. В транзакции находится memo с ID события и регистрации. Rails подтверждает билет только после проверки транзакции, подписавшего кошелька, memo, программы Token-2022, supply и token account владельца через официальный Solana JSON-RPC.

### Регистрация аккаунта

Аккаунт можно создать через кнопку «Войти» или при оформлении билета. Форма проверяет имя, email, пароль от 8 символов и его повтор; Rails повторяет проверки и не допускает дублирования email. В iOS-приложении также есть вход через Google с проверкой токена на сервере. После входа из карточки события отдельный шаг объясняет подключение Phantom. Подтверждение владения email при регистрации с паролем пока не настроено.

### Запуск

Нужны Docker, Node.js `>=22.13`, Phantom в сети Devnet и немного тестовых Devnet SOL для комиссии и rent.

```sh
cp .env.example .env
# замените JWT_SECRET в .env
docker compose up --build -d db api
npm install
npm run dev
```

После входа нажмите **Connect Phantom**, подтвердите подпись сообщения и выберите событие. Phantom покажет транзакцию выпуска билета. После подтверждения на странице билета появятся `Solana Verified`, адрес токена и ссылка на Solana Explorer. При check-in кошелёк организатора подписывает отдельную memo-транзакцию, поэтому факт использования также получает проверяемую запись в Devnet.

Для локальных тестовых аккаунтов посетителя, организатора и администратора выполните `docker compose exec api bin/rails runner script/create_local_demo_accounts.rb`, затем `docker compose exec api cat tmp/demo_accounts.txt`. Пароли генерируются заново и не попадают в Git. В каталоге восемь демо-событий и три авторские 3D-обложки; новая обложка выбирается случайно один раз при создании события.

Приватный ключ Phantom никогда не отправляется в Evently. Пользователь подписывает challenge и blockchain-транзакцию внутри кошелька.

### Учебные работы до РК1

В [coursework/rk1](coursework/rk1/README.md) находятся Rust CLI, собственная Solana Program,
Anchor Counter, профиль PDA, учебный токен ELAB и проверка полного сценария Evently.
Доказательства локального запуска отделены от анализа публичной Devnet-транзакции.
Учебный ELAB передаваем; билеты основного продукта остаются непередаваемыми.

## Solana — продолжение, недели 8–15

[Недельные работы РК2](coursework/rk2/README.md): казначейство мероприятия,
доли спонсоров, SPL CPI, Raydium CLMM и интерфейс Evently Treasury.
Каждая неделя находится в отдельной папке и добавляется отдельным коммитом.
