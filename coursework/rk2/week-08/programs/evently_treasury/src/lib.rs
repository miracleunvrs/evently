// Adapted for Evently from 0xnurda/vault-dev; see SOURCES.md.
use anchor_lang::prelude::*;
use anchor_spl::token::{self, Burn, Mint, MintTo, Token, TokenAccount, Transfer};

pub mod event;

declare_id!("9qnd9EnwZHzc3qdkLKip5eQbSCjRpvgb4grgBR8AWo2o");

#[program]
pub mod evently_treasury {
    use super::*;

    /// Создать vault для конкретного SPL-токена.
    /// Создаёт: VaultState PDA, vault_token_account PDA, share_mint PDA.
    pub fn initialize_vault(
        ctx: Context<InitializeVault>,
        event_id: String,
        title: String,
        funding_deadline: i64,
    ) -> Result<()> {
        event::validate_event(
            &event_id,
            &title,
            funding_deadline,
            Clock::get()?.unix_timestamp,
        )
        .map_err(|e| match e {
            event::EventError::InvalidMetadata => error!(VaultError::InvalidEvent),
            event::EventError::FundingClosed => error!(VaultError::FundingClosed),
        })?;
        let vault = &mut ctx.accounts.vault_state;
        vault.admin = ctx.accounts.admin.key();
        vault.token_mint = ctx.accounts.token_mint.key();
        vault.vault_token_account = ctx.accounts.vault_token_account.key();
        vault.share_mint = ctx.accounts.share_mint.key();
        vault.total_tokens = 0;
        vault.total_shares = 0;
        vault.bump = ctx.bumps.vault_state;
        vault.event_id = event_id;
        vault.title = title;
        vault.funding_deadline = funding_deadline;

        msg!("Vault initialized for mint: {}", vault.token_mint);
        Ok(())
    }

    /// Создать личную «карточку» пользователя в vault.
    /// У каждого пользователя ровно одна карточка (PDA от vault + user).
    pub fn create_user_card(ctx: Context<CreateUserCard>) -> Result<()> {
        let card = &mut ctx.accounts.user_card;
        card.vault = ctx.accounts.vault_state.key();
        card.owner = ctx.accounts.user.key();
        card.bump = ctx.bumps.user_card;

        msg!("User card created for: {}", card.owner);
        Ok(())
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// Accounts
// ─────────────────────────────────────────────────────────────────────────────

#[derive(Accounts)]
pub struct InitializeVault<'info> {
    /// VaultState PDA — seeds: ["vault", token_mint]
    #[account(
        init,
        payer = admin,
        space = VaultState::LEN,
        seeds = [b"vault", token_mint.key().as_ref()],
        bump,
    )]
    pub vault_state: Account<'info, VaultState>,

    /// Token account, принадлежащий vault PDA
    #[account(
        init,
        payer = admin,
        token::mint = token_mint,
        token::authority = vault_state,
        seeds = [b"vault_tokens", token_mint.key().as_ref()],
        bump,
    )]
    pub vault_token_account: Account<'info, TokenAccount>,

    /// Mint для shares — выпускается vault PDA
    #[account(
        init,
        payer = admin,
        mint::decimals = 6,
        mint::authority = vault_state,
        seeds = [b"share_mint", token_mint.key().as_ref()],
        bump,
    )]
    pub share_mint: Account<'info, Mint>,

    /// SPL-токен, который принимает vault
    pub token_mint: Account<'info, Mint>,

    #[account(mut)]
    pub admin: Signer<'info>,

    pub token_program: Program<'info, Token>,
    pub system_program: Program<'info, System>,
    pub rent: Sysvar<'info, Rent>,
}

#[derive(Accounts)]
pub struct CreateUserCard<'info> {
    #[account(
        seeds = [b"vault", vault_state.token_mint.as_ref()],
        bump = vault_state.bump,
    )]
    pub vault_state: Account<'info, VaultState>,

    /// UserCard PDA — seeds: ["user_card", vault_state, user]
    #[account(
        init,
        payer = user,
        space = UserCard::LEN,
        seeds = [b"user_card", vault_state.key().as_ref(), user.key().as_ref()],
        bump,
    )]
    pub user_card: Account<'info, UserCard>,

    #[account(mut)]
    pub user: Signer<'info>,

    pub system_program: Program<'info, System>,
}

// ─────────────────────────────────────────────────────────────────────────────
// State
// ─────────────────────────────────────────────────────────────────────────────

#[account]
#[derive(Default)]
pub struct VaultState {
    pub event_id: String,      // Evently public event identifier (max 64 bytes)
    pub title: String,         // max 80 UTF-8 bytes
    pub funding_deadline: i64, // contributions close at this Unix timestamp
    pub admin: Pubkey,         // 32
    pub token_mint: Pubkey,    // 32 — SPL-токен vault'а
    pub vault_token_account: Pubkey, // 32 — PDA для токенов
    pub share_mint: Pubkey,    // 32 — mint для shares
    pub total_tokens: u64,     // 8  — всего токенов в vault
    pub total_shares: u64,     // 8  — всего выпущено shares
    pub bump: u8,              // 1
    pub token_mint_b: Pubkey,  // 32 — второй токен пары (неделя 12), default = нет
    pub vault_token_account_b: Pubkey, // 32 — PDA для TOKEN_B
    pub position_nft_mint: Pubkey, // 32 — NFT открытой позиции (неделя 13), default = нет
    pub in_market: bool,       // 1  — деньги в TOKEN_B/позиции: deposit и withdraw на паузе
}

impl VaultState {
    pub const LEN: usize =
        8 + 4 + 64 + 4 + 80 + 8 + 32 + 32 + 32 + 32 + 8 + 8 + 1 + 32 + 32 + 32 + 1;
}

/// Карточка пользователя в vault.
#[account]
#[derive(Default)]
pub struct UserCard {
    pub vault: Pubkey,  // 32 — к какому vault относится
    pub owner: Pubkey,  // 32 — владелец карточки
    pub deposited: u64, // 8 — сколько токенов внёс пользователь
    pub shares: u64,    // 8 — сколько shares у пользователя
    pub bump: u8,       // 1
}

impl UserCard {
    pub const LEN: usize = 8 + 32 + 32 + 8 + 8 + 1;
}

// ─────────────────────────────────────────────────────────────────────────────
// Errors
// ─────────────────────────────────────────────────────────────────────────────

#[error_code]
pub enum VaultError {
    #[msg("Event ID or title is empty or exceeds its UTF-8 byte limit")]
    InvalidEvent,
    #[msg("Funding deadline has passed")]
    FundingClosed,
    #[msg("Treasury has outstanding shares but no assets; deposits are disabled")]
    Insolvent,
    #[msg("Requested shares exceed total supply")]
    ExcessShares,
    #[msg("A to B swap exceeds 50% of the available event reserve")]
    SwapLimit,
    #[msg("Amount must be greater than zero")]
    ZeroAmount,
    #[msg("Shares would be zero - deposit too small")]
    SharesTooSmall,
    #[msg("Vault is empty")]
    VaultEmpty,
    #[msg("Withdraw amount too small")]
    WithdrawTooSmall,
    #[msg("Math overflow")]
    MathOverflow,
    #[msg("Unauthorized: only admin can call this")]
    Unauthorized,
    #[msg("Vault funds are in the market: deposit/withdraw paused until sync_vault")]
    InMarket,
    #[msg("Pair token (TOKEN_B) is not set: call add_pair_token")]
    PairNotSet,
    #[msg("Pair token must differ from vault token")]
    SameToken,
    #[msg("Pool does not match vault token pair")]
    WrongPool,
    #[msg("tick_lower must be less than tick_upper")]
    InvalidTickRange,
    #[msg("Position is already open")]
    PositionAlreadyOpen,
    #[msg("No open position")]
    NoOpenPosition,
    #[msg("Cannot sync: position is still open, call close_position first")]
    PositionOpen,
    #[msg("Cannot sync: vault still holds TOKEN_B, swap it back to TOKEN_A first")]
    TokenBNotZero,
}
