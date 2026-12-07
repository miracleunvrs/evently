//! Integer share accounting used directly by the on-chain deposit/withdraw handlers.
#[derive(Debug, PartialEq)]
pub enum QuoteError {
    ZeroAmount,
    Insolvent,
    Empty,
    TooSmall,
    Overflow,
    ExcessShares,
}
pub fn deposit_shares(amount: u64, tokens: u64, shares: u64) -> Result<u64, QuoteError> {
    if amount == 0 {
        return Err(QuoteError::ZeroAmount);
    }
    if shares == 0 {
        return Ok(amount);
    }
    if tokens == 0 {
        return Err(QuoteError::Insolvent);
    }
    mul_div(amount, shares, tokens)
}
pub fn withdraw_tokens(amount: u64, tokens: u64, shares: u64) -> Result<u64, QuoteError> {
    if amount == 0 {
        return Err(QuoteError::ZeroAmount);
    }
    if shares == 0 {
        return Err(QuoteError::Empty);
    }
    if amount > shares {
        return Err(QuoteError::ExcessShares);
    }
    mul_div(amount, tokens, shares)
}
fn mul_div(a: u64, b: u64, c: u64) -> Result<u64, QuoteError> {
    let value = (a as u128) * (b as u128) / (c as u128);
    let value = u64::try_from(value).map_err(|_| QuoteError::Overflow)?;
    if value == 0 {
        Err(QuoteError::TooSmall)
    } else {
        Ok(value)
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn initial_deposit() {
        assert_eq!(deposit_shares(100, 0, 0), Ok(100));
    }
    #[test]
    fn three_sponsors() {
        let mut tokens = 0;
        let mut supply = 0;
        let mut issued = vec![];
        for amount in [100, 50, 25] {
            let n = deposit_shares(amount, tokens, supply).unwrap();
            tokens += amount;
            supply += n;
            issued.push(n);
        }
        assert_eq!(issued, [100, 50, 25]);
        assert_eq!((tokens, supply), (175, 175));
        for n in issued {
            let out = withdraw_tokens(n, tokens, supply).unwrap();
            tokens -= out;
            supply -= n;
        }
        assert_eq!((tokens, supply), (0, 0));
    }
    #[test]
    fn profit_and_loss() {
        assert_eq!(withdraw_tokens(100, 1100, 1000), Ok(110));
        assert_eq!(withdraw_tokens(100, 900, 1000), Ok(90));
    }
    #[test]
    fn rounds_down() {
        assert_eq!(deposit_shares(2, 3, 2), Ok(1));
        assert_eq!(withdraw_tokens(2, 2, 3), Ok(1));
    }
    #[test]
    fn rejects_dust() {
        assert_eq!(deposit_shares(1, 10, 1), Err(QuoteError::TooSmall));
        assert_eq!(withdraw_tokens(1, 1, 10), Err(QuoteError::TooSmall));
    }
    #[test]
    fn zero_rejected() {
        assert_eq!(deposit_shares(0, 0, 0), Err(QuoteError::ZeroAmount));
        assert_eq!(withdraw_tokens(0, 0, 0), Err(QuoteError::ZeroAmount));
    }
    #[test]
    fn insolvency_is_not_first_deposit() {
        assert_eq!(deposit_shares(10, 0, 100), Err(QuoteError::Insolvent));
    }
    #[test]
    fn empty_and_excess() {
        assert_eq!(withdraw_tokens(1, 0, 0), Err(QuoteError::Empty));
        assert_eq!(withdraw_tokens(11, 10, 10), Err(QuoteError::ExcessShares));
    }
    #[test]
    fn u64_limits() {
        assert_eq!(
            deposit_shares(u64::MAX, 1, u64::MAX),
            Err(QuoteError::Overflow)
        );
        assert_eq!(withdraw_tokens(u64::MAX, u64::MAX, u64::MAX), Ok(u64::MAX));
    }
    #[test]
    fn last_sponsor_receives_rounding_remainder() {
        assert_eq!(withdraw_tokens(3, 10, 3), Ok(10));
    }
}
