# Источники и адаптация

Учебная база: [0xnurda/vault-dev, students-vault-card](https://github.com/0xnurda/vault-dev/tree/students-vault-card),
снимок `0da0a3b26edc331a4eac35c67b0dd76151c63940` от 23.11.2026.
Структура Anchor аккаунтов, базовые SPL CPI, Raydium CPI и исходный клиент основаны на примере преподавателя.
Это адаптация учебного примера, а не заявление о самостоятельном авторстве всех исходников.

Изменения Evently: публичный ID/название события и срок сбора в VaultState; валидация UTF-8;
запрет взносов после срока; модуль целочисленных расчётов с тестами и защитой от обнуления активов;
лимит A→B до половины текущего резерва; собственный Program ID; отдельные недельные версии;
интерфейс спонсирования и документация защиты. Папки содержат только возможности своей недели.

Официальные API: [Anchor](https://www.anchor-lang.com/docs),
[SPL Token](https://spl.solana.com/token), [Raydium SDK v2](https://github.com/raydium-io/raydium-sdk-V2),
[Raydium CPI](https://github.com/raydium-io/raydium-cpi/tree/anchor-0.31.1).

РК1 находится в `../../rk1`; основной Evently — в корне этого же репозитория.
