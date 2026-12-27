use clap::{CommandFactory, Parser};
use clap_complete::{Shell, generate};
use cli::{ShellCompletion, WallpaperArgs, WallpaperSubcommand};
use color_eyre::eyre::{OptionExt, Result};
use common::{
    full_path,
    wallpaper::{self, WallInfo, wallpaper_url},
};
use execute::Execute;
use std::{
    io::{Read, Write},
    path::{Path, PathBuf},
};

mod backup;
mod cli;
mod crop;
mod dedupe;
mod metadata;
mod search;
pub mod swayimg;
mod wallfacer;

fn get_random_wallpaper(image_or_dir: Option<&PathBuf>) -> Result<String> {
    match image_or_dir {
        // use stdin instead
        Some(p) if p == "-" => {
            let mut buf = Vec::new();
            std::io::stdin().read_to_end(&mut buf)?;

            // valid image, write stdin to a file
            if let Ok(format) = image::guess_format(&buf) {
                // need to write the extension or Image has problems guessing the format later
                let ext = format.extensions_str()[0];

                let output = format!("/tmp/__wall__{}.{ext}", fastrand::u32(10000..));
                std::fs::write(&output, &buf)?;
                Ok(output)
            } else {
                let s = String::from_utf8(buf)?;
                let path = std::fs::canonicalize(s.trim());
                Ok(path?.to_string_lossy().to_string())
            }
        }
        Some(image_or_dir) => {
            if image_or_dir.is_dir() {
                Ok(wallpaper::random_from_dir(image_or_dir))
            } else {
                Ok(std::fs::canonicalize(image_or_dir)?
                    .to_string_lossy()
                    .to_string())
            }
        }
        None => Ok(wallpaper::random_from_dir(wallpaper::dir())),
    }
}

fn wallpaper_rm(wallpaper: &str) -> Result<()> {
    let current = wallpaper::current()?;

    print!("Delete {current}? (y/N): ");
    std::io::stdout().flush()?;

    let mut input = String::new();
    std::io::stdin().read_line(&mut input)?;

    if input.trim().eq_ignore_ascii_case("y") {
        // load next wallpaper
        wallpaper::set(wallpaper)?;

        write_wallpaper_history(PathBuf::from(wallpaper))?;

        std::fs::remove_file(&current)?;
    }

    Ok(())
}

pub fn write_wallpaper_history(wallpaper: PathBuf) -> Result<()> {
    // not a wallpaper from the wallpapers dir
    if wallpaper.parent() != Some(&wallpaper::dir()) {
        return Ok(());
    }

    let mut history: Vec<(_, _)> = wallpaper::history()?.into_iter().collect();
    // insert or update timestamp if wallpaper wasn't the last 3 shown
    if history.iter().take(3).all(|(path, _)| path != &wallpaper) {
        history.insert(0, (wallpaper, jiff::ZonedDateTime::now()));
    }
    // dedup by path, wallpaper writes an entry for each monitor
    history.dedup_by(|a, b| a.0 == b.0);

    // update the history csv
    let history_csv = full_path("~/Pictures/wallpapers_history.csv");
    let writer = std::io::BufWriter::new(std::fs::File::create(history_csv)?);
    let mut wtr = csv::WriterBuilder::new()
        .has_headers(false)
        .from_writer(writer);

    for (path, dt) in &history {
        let filename = path
            .file_name()
            .and_then(|p| p.to_str())
            .ok_or_eyre("Could not get filename")?;

        let row = [
            filename,
            &format!("{:.0}", dt.timestamp().display_with_offset(dt.offset())),
        ];

        wtr.write_record(row)?;
    }
    wtr.flush()?;

    Ok(())
}

pub fn filter_images_by_faces<P>(
    images: &[P],
    face_args: &cli::WallpaperFilterArgs,
) -> impl Iterator<Item = String>
where
    P: AsRef<Path> + std::clone::Clone,
{
    images
        .iter()
        .filter(|img| {
            let faces = WallInfo::from_path(img.as_ref())
                .unwrap_or_else(|e| {
                    panic!("Error reading WallInfo for {}: {e}", img.as_ref().display())
                })
                .faces
                .len();

            if face_args.no_faces && faces != 0 {
                return false;
            }

            if face_args.single_face && faces != 1 {
                return false;
            }

            if face_args.multiple_faces && faces < 2 {
                return false;
            }

            true
        })
        .filter_map(|img| Some(img.as_ref().to_str()?.to_string()))
}

fn main() -> Result<()> {
    let args = WallpaperArgs::parse();

    let is_reload = args.reload || args.command == Some(WallpaperSubcommand::Reload);

    // handle subcommand
    if !is_reload && let Some(command) = args.command {
        match command {
            WallpaperSubcommand::Generate(args) => {
                let mut cmd = WallpaperArgs::command();
                match &args.shell {
                    ShellCompletion::Bash => {
                        generate(Shell::Bash, &mut cmd, "wallpaper", &mut std::io::stdout());
                    }
                    ShellCompletion::Zsh => {
                        generate(Shell::Zsh, &mut cmd, "wallpaper", &mut std::io::stdout());
                    }
                    ShellCompletion::Fish => {
                        generate(Shell::Fish, &mut cmd, "wallpaper", &mut std::io::stdout());
                    }
                }
            }
            WallpaperSubcommand::Current(args) => {
                if let Ok(wall) = wallpaper::current() {
                    if args.url {
                        if let Some(url) = wallpaper_url(&wall) {
                            // copy to clipboard
                            execute::command!("wl-copy").arg(&url).execute()?;
                            println!("{url}");
                        } else {
                            eprintln!("Unknown url");
                            std::process::exit(0);
                        }
                    } else {
                        println!("{wall}");
                    }
                } else {
                    eprintln!("Failed to get current wallpaper");
                    std::process::exit(1);
                }
            }
            WallpaperSubcommand::Rm => {
                wallpaper_rm(&get_random_wallpaper(args.image_or_dir.as_ref())?)?;
            }
            WallpaperSubcommand::History(args) => swayimg::show_history(&args)?,
            WallpaperSubcommand::Select(args) => swayimg::show_swayimg(&args)?,
            WallpaperSubcommand::Dedupe => dedupe::dedupe()?,
            WallpaperSubcommand::Edit(args) => wallfacer::edit(args)?,
            WallpaperSubcommand::Add(args) => wallfacer::add(args)?,
            WallpaperSubcommand::Search(args) => search::search(args)?,
            WallpaperSubcommand::Backup(args) => backup::backup(args)?,
            WallpaperSubcommand::Remote(args) => backup::remote(args)?,
            WallpaperSubcommand::Crop(args) => crop::crop(&args)?,
            WallpaperSubcommand::Metadata(args) => {
                metadata::metadata(args)?;
            }
            WallpaperSubcommand::Reload => {} // handled later
        }
        return Ok(());
    }

    let wallpaper = if is_reload {
        wallpaper::current()?
    } else {
        get_random_wallpaper(args.image_or_dir.as_ref())?
    };

    if !args.skip_wallpaper {
        if is_reload {
            wallpaper::reload()?;
        } else {
            wallpaper::set(&wallpaper)?;
        }

        if !is_reload && !args.skip_history {
            write_wallpaper_history(PathBuf::from(wallpaper))?;
        }
    }

    Ok(())
}
