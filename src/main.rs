#![forbid(unsafe_code)]

mod cli;
mod docs;
mod error;
mod filesystem;
mod image;
mod live_event;
mod metadata;
mod observation;
mod public_schema;
mod query;
mod run;
mod run_deletion;
mod run_record;
mod runtime_config;
mod state;
mod storage;
#[cfg(target_os = "linux")]
mod storage_management;

fn main() {
    let exit = match cli::run() {
        Ok(code) => code,
        Err(error) => {
            error::emit(&error);
            1
        }
    };
    std::process::exit(exit.into());
}
