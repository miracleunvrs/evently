# Неделя 8 — Казначейство мероприятия и карточка спонсора

Руслан Кочетов · AlmaU · Evently · Solana coursework

Это последовательный снимок Evently для недели 8. Исходники предыдущих возможностей включены,
чтобы папка запускалась самостоятельно; следующая неделя развивает этот код.

## Предметная область

Организатор создаёт казначейство конкретного события Evently: `event_id`, `title`, `funding_deadline`.
Спонсор создаёт карточку PDA, вносит учебные SPL-токены и получает долю (shares).
Доля даёт право вывести часть текущего резерва. Это учебное спонсирование;
shares не являются QR-билетами и не предоставляют право прохода на мероприятие.
Одно событие использует отдельный mint; один treasury на mint. Публичный event ID задаёт организатор;
серверная проверка владения событием из Rails в этот учебный модуль пока не подключена.

## Что добавлено на этой неделе

Казначейство мероприятия и карточка спонсора. См. `programs/evently_treasury/src/`, `tests/` и `scripts/`.
Недельная карта и различия: [общий README](../README.md).

## Запуск

Из корня репозитория: `cd coursework/rk2/week-08`.
Инструменты: Rust, Solana CLI, Anchor **0.31.1**, Node **22.13+**.

```sh
export PATH="$HOME/.cargo/bin:$PATH"
bash scripts/check-offline.sh
bash scripts/bootstrap-wallet.sh
# Copy the printed ANCHOR_WALLET export into this terminal.
npm install
anchor build
anchor keys sync
anchor build
```

`anchor keys sync` на новой машине заменит Program ID: после пересборки обновите IDL командой
`npm run sync-idl`. Ключи в Git не сохраняются. Для devnet создайте отдельный учебный кошелёк
в `work/evently-devnet/payer.json` от корня репозитория и задайте `ANCHOR_WALLET`
его **абсолютным** путём. Получите бесплатный devnet SOL через https://faucet.solana.com.

```sh
anchor deploy --provider.cluster devnet
npm run test:chain
```

Для недель 8–10 можно проверить контракт локально: `npm run test:local`.
С недели 12 Raydium CPI рассчитан на devnet: обычный локальный валидатор без клонирования Raydium не подходит.
Файлы интеграционных тестов выполняют реальные тестовые переводы, создают новые токены и аккаунты.
Не запускайте их с кошельком mainnet. `npm test` проверяет чистые функции без сети;
он не заменяет сборку Anchor и интеграционные тесты.

## Сдать

Ссылку на эту папку и **отдельный коммит недели 8**.
Для on-chain заданий дополнительно приложить собственные адреса и signatures из devnet со ссылками Explorer.
Текущий статус: [evidence/STATUS.md](evidence/STATUS.md).
Заимствованная учебная база и изменения: [SOURCES.md](SOURCES.md).
