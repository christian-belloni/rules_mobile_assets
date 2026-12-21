use std::{
    fs::File,
    io::{BufWriter, Write},
    path::PathBuf,
};

use clap::{Parser, Subcommand};
use image::{codecs::png::PngEncoder, GenericImageView, ImageEncoder, ImageReader};
use image_webp::WebPEncoder;
use resvg::tiny_skia::PremultipliedColorU8;

fn main() {
    let args = Args::parse();
    match args.command {
        Command::Convert { image, out } => {
            let image = ImageReader::open(&image)
                .unwrap()
                .with_guessed_format()
                .unwrap()
                .decode()
                .unwrap();
            let mut out = BufWriter::new(
                std::fs::OpenOptions::new()
                    .write(true)
                    .truncate(true)
                    .create(true)
                    .open(&out)
                    .unwrap(),
            );
            let encoder = PngEncoder::new(&mut out);

            encoder
                .write_image(
                    image.as_bytes(),
                    image.dimensions().0,
                    image.dimensions().1,
                    image.color().into(),
                )
                .unwrap();
        }
        Command::Resize {
            svg,
            out,
            size,
            webp,
        } => {
            // No fonts are loaded and no resources directory is provided, so the
            // action only reads the SVG passed on the command line. SVGs that rely
            // on text are rejected below.
            let opt = resvg::usvg::Options::default();
            let svg_data = std::fs::read(&svg).unwrap();

            if let Err(message) = validate_svg(&svg, &svg_data) {
                eprintln!("{}", message);
                std::process::exit(1);
            }

            let tree = resvg::usvg::Tree::from_data(&svg_data, &opt, &resvg::usvg::Resolvers::default()).unwrap();

            let mut pixmap = resvg::tiny_skia::Pixmap::new(size, size).unwrap();
            let current_size = tree.size();

            let transform_x = size as f32 / current_size.width();
            let transform_y = size as f32 / current_size.height();

            resvg::render(
                &tree,
                resvg::tiny_skia::Transform::from_scale(transform_x, transform_y),
                &mut pixmap.as_mut(),
            );

            pixmap.pixels_mut().iter_mut().for_each(|pix| {
                if !pix.is_opaque() {
                    *pix = PremultipliedColorU8::from_rgba(255, 255, 255, 255).unwrap()
                }
            });

            if webp {
                let out = File::create(&out).unwrap();
                let mut out = BufWriter::new(out);
                let encoder = WebPEncoder::new(&mut out);
                encoder
                    .encode(
                        pixmap.data(),
                        pixmap.width(),
                        pixmap.height(),
                        image_webp::ColorType::Rgba8,
                    )
                    .unwrap();
                out.flush().unwrap();
            } else {
                pixmap.save_png(&out).unwrap();
            }
        }
    }
}

fn validate_svg(svg: &std::path::Path, svg_data: &[u8]) -> Result<(), String> {
    if contains_text(svg_data) {
        return Err(format!(
            "error: {} contains <text> elements, which are not supported because no fonts are loaded",
            svg.display()
        ));
    }
    Ok(())
}

fn contains_text(svg_data: &[u8]) -> bool {
    let text = std::str::from_utf8(svg_data).unwrap();
    let doc = roxmltree::Document::parse(text).unwrap();
    doc.descendants()
        .any(|node| node.is_element() && node.tag_name().name() == "text")
}

#[derive(Debug, clap::Parser)]
struct Args {
    #[command(subcommand)]
    command: Command,
}

#[cfg(test)]
mod tests {
    use std::path::Path;

    use super::{contains_text, validate_svg};

    #[test]
    fn plain_svg_has_no_text() {
        assert!(!contains_text(
            br#"<svg xmlns="http://www.w3.org/2000/svg"><rect width="1" height="1"/></svg>"#
        ));
    }

    #[test]
    fn text_element_is_detected() {
        assert!(contains_text(
            br#"<svg xmlns="http://www.w3.org/2000/svg"><text>x</text></svg>"#
        ));
    }

    #[test]
    fn nested_text_element_is_detected() {
        assert!(contains_text(
            br#"<svg xmlns="http://www.w3.org/2000/svg"><g><text>x</text></g></svg>"#
        ));
    }

    #[test]
    fn text_svg_is_rejected() {
        let err = validate_svg(
            Path::new("icon.svg"),
            br#"<svg xmlns="http://www.w3.org/2000/svg"><text>x</text></svg>"#,
        )
        .unwrap_err();
        assert!(err.contains("contains <text>"));
    }

    #[test]
    fn plain_svg_is_accepted() {
        assert!(validate_svg(
            Path::new("icon.svg"),
            br#"<svg xmlns="http://www.w3.org/2000/svg"><rect width="1" height="1"/></svg>"#,
        )
        .is_ok());
    }
}

#[derive(Subcommand, Debug, Clone)]
enum Command {
    Convert {
        #[clap(long)]
        image: PathBuf,

        #[clap(long)]
        out: PathBuf,
    },
    Resize {
        #[clap(long)]
        /// Input svg
        svg: PathBuf,
        #[clap(long)]
        /// Output path
        out: PathBuf,
        #[clap(long)]
        /// Output size in pixels
        size: u32,

        #[clap(long, default_value = "false")]
        webp: bool,
    },
}
