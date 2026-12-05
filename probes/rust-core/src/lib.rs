//! Probe: one UniFFI function that wraps `musicindex_value::amount::split_amount`.
//!
//! This crate is research for the Rust core probe. It is not a design of
//! Rainbrook, and its code does not go to `main`.

use musicindex_value::amount::{self, AmountError, Entry, Payment, SongBlock};
use musicindex_value::parse_share;

uniffi::setup_scaffolding!();

/// One recipient entry of a value block.
#[derive(uniffi::Record)]
pub struct ProbeEntry {
    /// The text of the `split` attribute. The function reads it with
    /// `parse_share`.
    pub share: String,
    /// `true` for `fee="true"`.
    pub fee: bool,
}

/// The value block of one song of a `podcast:valueTimeSplit`.
#[derive(uniffi::Record)]
pub struct ProbeSongBlock {
    /// The `remotePercentage`, from 0 to 100. `None` is 100.
    pub remote_percentage: Option<f64>,
    /// The recipient entries of the song.
    pub entries: Vec<ProbeEntry>,
}

/// The data of one payment.
#[derive(uniffi::Record)]
pub struct ProbePayment {
    /// The full amount, in millisats.
    pub amount_msat: u64,
    /// The percent of each app recipient.
    pub app_percents: Vec<f64>,
    /// The entries of the episode block.
    pub episode: Vec<ProbeEntry>,
    /// The song blocks of the payment.
    pub songs: Vec<ProbeSongBlock>,
}

/// The part of each recipient, in millisats.
#[derive(Debug, PartialEq, Eq, uniffi::Record)]
pub struct ProbeParts {
    /// The part of each app recipient.
    pub app: Vec<u64>,
    /// The part of each entry of the episode block.
    pub episode: Vec<u64>,
    /// The part of each entry of each song block.
    pub songs: Vec<Vec<u64>>,
}

/// The cause of a payment that the function cannot divide.
#[derive(Debug, PartialEq, Eq, uniffi::Error)]
pub enum ProbeAmountError {
    /// An app percent is not valid.
    AppPercent,
    /// A `remotePercentage` is not valid.
    RemotePercentage,
}

impl std::fmt::Display for ProbeAmountError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        let error = match self {
            Self::AppPercent => AmountError::AppPercent,
            Self::RemotePercentage => AmountError::RemotePercentage,
        };
        error.fmt(f)
    }
}

impl std::error::Error for ProbeAmountError {}

impl From<AmountError> for ProbeAmountError {
    fn from(error: AmountError) -> Self {
        match error {
            AmountError::AppPercent => Self::AppPercent,
            AmountError::RemotePercentage => Self::RemotePercentage,
        }
    }
}

fn entries(entries: Vec<ProbeEntry>) -> Vec<Entry> {
    entries
        .into_iter()
        .map(|entry| Entry {
            share: parse_share(&entry.share),
            fee: entry.fee,
        })
        .collect()
}

/// The part of each recipient of `payment`, in millisats (musicindex ADR 0114).
///
/// # Errors
///
/// [`ProbeAmountError`] when an app percent or a `remotePercentage` is not
/// valid.
#[uniffi::export]
pub fn probe_split_amount(payment: ProbePayment) -> Result<ProbeParts, ProbeAmountError> {
    let payment = Payment {
        amount_msat: payment.amount_msat,
        app_percents: payment.app_percents,
        episode: entries(payment.episode),
        songs: payment
            .songs
            .into_iter()
            .map(|song| SongBlock {
                remote_percentage: song.remote_percentage,
                entries: entries(song.entries),
            })
            .collect(),
    };
    let parts = amount::split_amount(&payment)?;
    Ok(ProbeParts {
        app: parts.app,
        episode: parts.episode,
        songs: parts.songs,
    })
}
