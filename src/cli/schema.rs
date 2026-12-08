use std::path::Path;

use anyhow::Result;
use clap::Subcommand;

use crate::state::State;

#[derive(Debug, Subcommand)]
pub(super) enum SchemaCommand {
    /// List public SQL Relations and their descriptions.
    List,
    /// Get one public SQL Relation's columns and semantics.
    Get {
        /// Public Relation name discovered with schema list.
        object: String,
        /// Omit descriptions and return names, types, and nullability only.
        #[arg(long)]
        compact: bool,
    },
}

pub(super) fn execute(state_path: &Path, command: SchemaCommand) -> Result<u8> {
    let state = State::open(state_path)?;
    let (object, include_descriptions) = match command {
        SchemaCommand::List => (None, true),
        SchemaCommand::Get { object, compact } => (Some(object), !compact),
    };
    let report = state.database().with_connection(|connection| {
        crate::public_schema::report(connection, object.as_deref(), include_descriptions)
    })?;
    super::emit(&report)?;
    Ok(0)
}
