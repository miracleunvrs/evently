//! Public Evently event metadata; UTF-8 bounds use bytes, as Borsh does.
#[derive(Debug, PartialEq)]
pub enum EventError {
    InvalidMetadata,
    FundingClosed,
}
pub fn validate_event(id: &str, title: &str, deadline: i64, now: i64) -> Result<(), EventError> {
    if id.trim().is_empty() || id.len() > 64 || title.trim().is_empty() || title.len() > 80 {
        return Err(EventError::InvalidMetadata);
    }
    funding_open(deadline, now)
}
pub fn funding_open(deadline: i64, now: i64) -> Result<(), EventError> {
    if deadline <= now {
        Err(EventError::FundingClosed)
    } else {
        Ok(())
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn evently_event_is_valid() {
        assert_eq!(
            validate_event("evently-42", "AlmaU Tech Day", 200, 100),
            Ok(())
        );
    }
    #[test]
    fn whitespace_is_invalid() {
        assert_eq!(
            validate_event("  ", "Title", 200, 100),
            Err(EventError::InvalidMetadata)
        );
    }
    #[test]
    fn title_is_required() {
        assert_eq!(
            validate_event("42", "  ", 200, 100),
            Err(EventError::InvalidMetadata)
        );
    }
    #[test]
    fn exact_byte_limit() {
        assert!(validate_event(&"a".repeat(64), &"я".repeat(40), 200, 100).is_ok());
    }
    #[test]
    fn unicode_exceeds_byte_limit() {
        assert_eq!(
            validate_event("42", &"я".repeat(41), 200, 100),
            Err(EventError::InvalidMetadata)
        );
    }
    #[test]
    fn identifier_limit() {
        assert!(validate_event(&"a".repeat(65), "Title", 200, 100).is_err());
    }
    #[test]
    fn deadline_boundary() {
        assert_eq!(funding_open(100, 100), Err(EventError::FundingClosed));
        assert_eq!(funding_open(100, 99), Ok(()));
    }
}
