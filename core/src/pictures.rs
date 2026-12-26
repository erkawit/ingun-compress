//! Making pictures smaller.
use std::fs;
use std::io::{Cursor, Write};
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::sync::atomic::{AtomicUsize, Ordering::Relaxed};

use image::metadata::Orientation;
use image::{DynamicImage, ImageDecoder, ImageFormat, ImageReader};
use img_parts::{Bytes, DynImage, ImageEXIF, ImageICC};
use serde::{Deserialize, Serialize};

use crate::job::{Fail, Job, Res, fail, threads};
use crate::paths::Draft;

#[derive(Deserialize)]
pub struct Options {
    /// `same`, `jpg`, `png` or `webp`
    pub format: String,
    /// 1 to 100, for JPG and WebP
    pub quality: u8,
    /// Longest side in pixels; 0 keeps the size.
    pub max_side: u32,
    /// Keeps camera details, which can include where a photo was taken.
    pub keep_info: bool,
}

#[derive(Serialize)]
pub struct Shrunk {
    pub source: PathBuf,
    pub path: Option<PathBuf>,
    pub from: u64,
    pub to: u64,
    /// `smaller`, `kept` (already as small as it gets), `animated` or an error code
    pub state: &'static str,
    pub detail: String,
}

pub fn shrink_all(inputs: &[PathBuf], dest: Option<&Path>, o: &Options, job: &Job) -> Res<Vec<Shrunk>> {
    let sizes: Vec<u64> = inputs.iter().map(|p| fs::metadata(p).map_or(0, |m| m.len())).collect();
    job.total.store(sizes.iter().sum(), Relaxed);
    let next = AtomicUsize::new(0);
    let done = Mutex::new(Vec::new());
    std::thread::scope(|s| {
        for _ in 0..threads().min(inputs.len()) {
            s.spawn(|| {
                while let Some(p) = inputs.get(next.fetch_add(1, Relaxed)) {
                    let i = inputs.iter().position(|q| std::ptr::eq(p, q)).unwrap();
                    if job.start(&p.file_name().unwrap_or_default().to_string_lossy()).is_err() {
                        break;
                    }
                    let to = dest.or(p.parent()).unwrap_or(Path::new("."));
                    // One picture that breaks its decoder must not stop the others.
                    let r = std::panic::catch_unwind(|| shrink(p, to, o)).unwrap_or_else(|_| fail("damaged", "the decoder failed"));
                    let r = r.unwrap_or_else(|f| Shrunk { source: p.clone(), path: None, from: sizes[i], to: sizes[i], state: f.code, detail: f.detail });
                    job.add(sizes[i]);
                    done.lock().unwrap().push((i, r));
                }
            });
        }
    });
    if job.cancel.load(Relaxed) {
        for (_, r) in done.into_inner().unwrap() {
            if let Some(p) = r.path {
                let _ = fs::remove_file(p);
            }
        }
        return fail("cancelled", "");
    }
    let mut v = done.into_inner().unwrap();
    v.sort_by_key(|x| x.0);
    Ok(v.into_iter().map(|x| x.1).collect())
}

fn bad(e: impl ToString) -> Fail {
    Fail { code: "damaged", detail: e.to_string() }
}

fn animated(data: &[u8], f: ImageFormat) -> bool {
    use image::AnimationDecoder;
    match f {
        ImageFormat::Gif => image::codecs::gif::GifDecoder::new(Cursor::new(data)).is_ok_and(|d| d.into_frames().take(2).count() > 1),
        ImageFormat::WebP => image::codecs::webp::WebPDecoder::new(Cursor::new(data)).is_ok_and(|d| d.has_animation()),
        ImageFormat::Png => image::codecs::png::PngDecoder::new(Cursor::new(data)).is_ok_and(|d| d.is_apng().unwrap_or(false)),
        _ => false,
    }
}

fn shrink(p: &Path, dest: &Path, o: &Options) -> Res<Shrunk> {
    let data = fs::read(p)?;
    let from = data.len() as u64;
    let reader = ImageReader::new(Cursor::new(&data[..])).with_guessed_format()?;
    let Some(source) = reader.format() else { return fail("unsupported", "unknown kind of picture") };
    let target = match o.format.as_str() {
        "jpg" => ImageFormat::Jpeg,
        "png" => ImageFormat::Png,
        "webp" => ImageFormat::WebP,
        _ if matches!(source, ImageFormat::Jpeg | ImageFormat::WebP) => source,
        _ => ImageFormat::Png,
    };
    if animated(&data, source) {
        return Ok(Shrunk { source: p.into(), path: None, from, to: from, state: "animated", detail: String::new() });
    }
    let mut dec = reader.into_decoder().map_err(|e| match e {
        image::ImageError::Unsupported(e) => Fail { code: "unsupported", detail: e.to_string() },
        e => bad(e),
    })?;
    let icc = dec.icc_profile().ok().flatten();
    let mut exif = dec.exif_metadata().ok().flatten();
    let turn = dec.orientation().unwrap_or(Orientation::NoTransforms);
    let mut img = DynamicImage::from_decoder(dec).map_err(bad)?;
    img.apply_orientation(turn);
    if let Some(e) = &mut exif {
        // The pixels are upright now.
        let _ = Orientation::remove_from_exif_chunk(e);
    }
    let resized = o.max_side > 0 && img.width().max(img.height()) > o.max_side;
    if resized {
        img = img.resize(o.max_side, o.max_side, image::imageops::FilterType::Lanczos3);
    }
    let mut out = encode(&img, target, o.quality.clamp(1, 100))?;
    let info = if o.keep_info { exif } else { None };
    if icc.is_some() || info.is_some() {
        out = with_info(out, icc, info)?;
    }
    let mut state = "smaller";
    if source == target && !resized && out.len() as u64 >= from {
        // Already tight. Without its details the original may still shrink a little.
        state = "kept";
        out = match (o.keep_info, turn) {
            (true, _) => data,
            (false, Orientation::NoTransforms) => without_info(&data).filter(|d| d.len() <= data.len()).unwrap_or(out),
            _ => out,
        };
    }
    let stem = p.file_stem().unwrap_or_default().to_string_lossy();
    let ext = match target {
        // Keeps .jpeg and .JPG as they were.
        t if t == source => p.extension().map_or("img".into(), |e| e.to_string_lossy().into_owned()),
        ImageFormat::Jpeg => "jpg".into(),
        ImageFormat::Png => "png".into(),
        _ => "webp".into(),
    };
    let (draft, mut f) = Draft::new(&dest.join(format!("{stem}-small.{ext}")))?;
    f.write_all(&out)?;
    drop(f);
    Ok(Shrunk { source: p.into(), path: Some(draft.keep()?), from, to: out.len() as u64, state, detail: String::new() })
}

fn encode(img: &DynamicImage, f: ImageFormat, q: u8) -> Res<Vec<u8>> {
    let mut out = Vec::new();
    match f {
        ImageFormat::Jpeg => {
            let rgb = on_white(img);
            let (w, h) = (u16::try_from(rgb.width()), u16::try_from(rgb.height()));
            let (Ok(w), Ok(h)) = (w, h) else { return fail("too_big", "JPG ends at 65535 pixels") };
            let mut e = jpeg_encoder::Encoder::new(&mut out, q);
            e.set_progressive(true);
            e.set_optimized_huffman_tables(true);
            e.set_sampling_factor(if q >= 90 { jpeg_encoder::SamplingFactor::F_1_1 } else { jpeg_encoder::SamplingFactor::F_2_2 });
            e.encode(rgb.as_raw(), w, h, jpeg_encoder::ColorType::Rgb).map_err(bad)?;
        }
        ImageFormat::WebP => {
            if img.width().max(img.height()) > 16383 {
                return fail("too_big", "WebP ends at 16383 pixels");
            }
            let mut c = webp::WebPConfig::new().map_err(|_| bad("WebP"))?;
            c.quality = q as f32;
            c.method = 5;
            let mem = if img.color().has_alpha() {
                let i = img.to_rgba8();
                webp::Encoder::from_rgba(&i, i.width(), i.height()).encode_advanced(&c)
            } else {
                let i = img.to_rgb8();
                webp::Encoder::from_rgb(&i, i.width(), i.height()).encode_advanced(&c)
            };
            out = mem.map_err(|e| bad(format!("{e:?}")))?.to_vec();
        }
        _ => {
            let raw = match img {
                DynamicImage::ImageRgb32F(_) => DynamicImage::ImageRgb8(img.to_rgb8()),
                DynamicImage::ImageRgba32F(_) => DynamicImage::ImageRgba8(img.to_rgba8()),
                i => i.clone(),
            };
            raw.write_to(&mut Cursor::new(&mut out), ImageFormat::Png).map_err(bad)?;
            // Lossless: tries filters, palettes and lower bit depths.
            out = oxipng::optimize_from_memory(&out, &oxipng::Options::from_preset(3)).map_err(bad)?;
        }
    }
    Ok(out)
}

/// JPG has no transparency.
fn on_white(img: &DynamicImage) -> image::RgbImage {
    if !img.color().has_alpha() {
        return img.to_rgb8();
    }
    let a = img.to_rgba8();
    image::RgbImage::from_fn(a.width(), a.height(), |x, y| {
        let [r, g, b, a] = a.get_pixel(x, y).0;
        let mix = |c: u8| ((c as u32 * a as u32 + 255 * (255 - a as u32) + 127) / 255) as u8;
        image::Rgb([mix(r), mix(g), mix(b)])
    })
}

fn with_info(data: Vec<u8>, icc: Option<Vec<u8>>, exif: Option<Vec<u8>>) -> Res<Vec<u8>> {
    let Some(mut i) = DynImage::from_bytes(Bytes::from(data)).map_err(bad)? else { return fail("internal", "") };
    i.set_icc_profile(icc.map(Bytes::from));
    i.set_exif(exif.map(Bytes::from));
    Ok(i.encoder().bytes().to_vec())
}

/// Drops camera details without touching the pixels.
fn without_info(data: &[u8]) -> Option<Vec<u8>> {
    let mut i = DynImage::from_bytes(Bytes::copy_from_slice(data)).ok()??;
    if let DynImage::Jpeg(j) = &mut i {
        // XMP, IPTC and comments can name people and places as well.
        let icc = j.icc_profile();
        j.segments_mut().retain(|s| !(matches!(s.marker(), 0xE1 | 0xE3..=0xED | 0xEF | 0xFE)));
        j.set_icc_profile(icc);
    }
    if let DynImage::Png(p) = &mut i {
        p.chunks_mut().retain(|c| !matches!(&c.kind(), b"tEXt" | b"zTXt" | b"iTXt" | b"tIME"));
    }
    if let DynImage::WebP(w) = &mut i {
        w.remove_chunks_by_id(*b"XMP ");
    }
    i.set_exif(None);
    Some(i.encoder().bytes().to_vec())
}
