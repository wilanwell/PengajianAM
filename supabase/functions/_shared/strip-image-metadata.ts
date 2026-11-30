/**
 * Removes privacy-sensitive metadata (GPS location, camera/device details,
 * timestamps, comments, XMP/IPTC) from profile photos before storage.
 *
 * Photos picked on Android keep their EXIF, including GPS coordinates, even
 * after image_picker resizes them, and other learners can download photos
 * shown on the leaderboard. Pixel data is copied unchanged. For JPEG the EXIF
 * Orientation tag is kept (rebuilt as a minimal EXIF block) because resized
 * Android photos rely on it to display the right way up.
 *
 * Throws MalformedImageError when the file structure cannot be parsed; the
 * caller rejects such uploads rather than storing unknown bytes.
 */
export class MalformedImageError extends Error {}

export type ImageExtension = 'jpg' | 'png' | 'webp'

export function stripImageMetadata(
  bytes: Uint8Array,
  extension: ImageExtension,
): Uint8Array {
  switch (extension) {
    case 'jpg':
      return stripJpeg(bytes)
    case 'png':
      return stripPng(bytes)
    case 'webp':
      return stripWebp(bytes)
  }
}

const ascii = (bytes: Uint8Array, start: number, length: number) =>
  String.fromCharCode(...bytes.subarray(start, start + length))

function concat(parts: Uint8Array[]): Uint8Array {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0))
  let offset = 0
  for (const part of parts) {
    out.set(part, offset)
    offset += part.length
  }
  return out
}

// ---------------------------------------------------------------- JPEG ----

function stripJpeg(bytes: Uint8Array): Uint8Array {
  if (bytes.length < 4 || bytes[0] !== 0xff || bytes[1] !== 0xd8) {
    throw new MalformedImageError('Not a JPEG file.')
  }
  const kept: Uint8Array[] = [bytes.subarray(0, 2)] // SOI
  let orientation: number | null = null
  let orientationInserted = false
  let offset = 2

  const insertOrientation = () => {
    if (orientationInserted) return
    orientationInserted = true
    if (orientation != null && orientation !== 1) {
      kept.push(minimalExifSegment(orientation))
    }
  }

  while (offset < bytes.length) {
    if (bytes[offset] !== 0xff) throw new MalformedImageError('Bad JPEG marker.')
    // Skip fill bytes.
    while (offset < bytes.length && bytes[offset] === 0xff) offset++
    if (offset >= bytes.length) throw new MalformedImageError('Truncated JPEG.')
    const marker = bytes[offset]
    const markerStart = offset - 1
    offset++

    if (marker === 0xd9) {
      // EOI before SOS: no image data.
      throw new MalformedImageError('JPEG has no image data.')
    }
    if ((marker >= 0xd0 && marker <= 0xd7) || marker === 0x01) {
      kept.push(bytes.subarray(markerStart, offset))
      continue
    }
    if (offset + 2 > bytes.length) throw new MalformedImageError('Truncated JPEG.')
    const length = (bytes[offset] << 8) | bytes[offset + 1]
    if (length < 2 || offset + length > bytes.length) {
      throw new MalformedImageError('Bad JPEG segment length.')
    }
    const segment = bytes.subarray(markerStart, offset + length)
    const payload = bytes.subarray(offset + 2, offset + length)
    offset += length

    if (marker === 0xda) {
      // Start of scan: everything after is image data (and EOI). Keep as is.
      insertOrientation()
      kept.push(segment, bytes.subarray(offset))
      return concat(kept)
    }

    const isApp = marker >= 0xe0 && marker <= 0xef
    if (marker === 0xe1 && ascii(payload, 0, 6) === 'Exif\0\0') {
      orientation ??= readExifOrientation(payload.subarray(6))
      continue // drop: GPS, device, timestamps, thumbnail
    }
    if (isApp) {
      const keep =
        (marker === 0xe0 && ascii(payload, 0, 5) === 'JFIF\0') ||
        (marker === 0xe0 && ascii(payload, 0, 5) === 'JFXX\0') ||
        (marker === 0xe2 && ascii(payload, 0, 12) === 'ICC_PROFILE\0') ||
        (marker === 0xee && ascii(payload, 0, 5) === 'Adobe')
      if (keep) kept.push(segment)
      // Other APPn (XMP, IPTC/Photoshop, maker data): drop.
      continue
    }
    if (marker === 0xfe) continue // COM comment: drop

    // DQT, DHT, SOFn, DRI, etc.: required for decoding. Orientation goes
    // right after the leading APP segments, before the first of these.
    insertOrientation()
    kept.push(segment)
  }
  throw new MalformedImageError('JPEG has no image data.')
}

/** Reads tag 0x0112 from IFD0 of a TIFF/EXIF block; null if absent. */
function readExifOrientation(tiff: Uint8Array): number | null {
  if (tiff.length < 8) return null
  const order = ascii(tiff, 0, 2)
  const little = order === 'II'
  if (!little && order !== 'MM') return null
  const u16 = (o: number) =>
    o + 2 > tiff.length ? -1 : little
      ? tiff[o] | (tiff[o + 1] << 8)
      : (tiff[o] << 8) | tiff[o + 1]
  const u32 = (o: number) =>
    o + 4 > tiff.length ? -1 : little
      ? (tiff[o] | (tiff[o + 1] << 8) | (tiff[o + 2] << 16)) + tiff[o + 3] * 0x1000000
      : tiff[o] * 0x1000000 + ((tiff[o + 1] << 16) | (tiff[o + 2] << 8) | tiff[o + 3])
  if (u16(2) !== 42) return null
  const ifd = u32(4)
  const count = u16(ifd)
  if (ifd < 8 || count < 0) return null
  for (let i = 0; i < count; i++) {
    const entry = ifd + 2 + i * 12
    if (entry + 12 > tiff.length) return null
    if (u16(entry) === 0x0112 && u16(entry + 2) === 3) {
      const value = u16(entry + 8)
      return value >= 1 && value <= 8 ? value : null
    }
  }
  return null
}

/** APP1 "Exif" segment holding only the Orientation tag (big-endian TIFF). */
function minimalExifSegment(orientation: number): Uint8Array {
  const tiff = [
    0x4d, 0x4d, 0x00, 0x2a, 0x00, 0x00, 0x00, 0x08, // "MM", 42, IFD0 at 8
    0x00, 0x01, // one entry
    0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, // Orientation, SHORT, 1
    0x00, orientation, 0x00, 0x00, // value
    0x00, 0x00, 0x00, 0x00, // no next IFD
  ]
  const payload = [0x45, 0x78, 0x69, 0x66, 0x00, 0x00, ...tiff] // "Exif\0\0"
  const length = payload.length + 2
  return Uint8Array.from([0xff, 0xe1, length >> 8, length & 0xff, ...payload])
}

// ----------------------------------------------------------------- PNG ----

const PNG_SIGNATURE = [137, 80, 78, 71, 13, 10, 26, 10]
// Allowlist: chunks needed to render the image. Everything else (text, EXIF,
// time, provenance/C2PA, private chunks) is dropped.
const PNG_KEPT = new Set([
  'IHDR', 'PLTE', 'IDAT', 'IEND', 'tRNS', 'cHRM', 'gAMA', 'iCCP', 'sBIT', 'sRGB',
  'pHYs', 'bKGD', 'acTL', 'fcTL', 'fdAT',
])

function stripPng(bytes: Uint8Array): Uint8Array {
  if (bytes.length < 8 || !PNG_SIGNATURE.every((n, i) => bytes[i] === n)) {
    throw new MalformedImageError('Not a PNG file.')
  }
  const kept: Uint8Array[] = [bytes.subarray(0, 8)]
  let offset = 8
  let sawEnd = false
  while (offset < bytes.length) {
    if (offset + 12 > bytes.length) throw new MalformedImageError('Truncated PNG.')
    const length =
      bytes[offset] * 0x1000000 +
      ((bytes[offset + 1] << 16) | (bytes[offset + 2] << 8) | bytes[offset + 3])
    const type = ascii(bytes, offset + 4, 4)
    const end = offset + 12 + length
    if (end > bytes.length) throw new MalformedImageError('Bad PNG chunk length.')
    if (PNG_KEPT.has(type)) kept.push(bytes.subarray(offset, end))
    offset = end
    if (type === 'IEND') {
      sawEnd = true
      break
    }
  }
  if (!sawEnd) throw new MalformedImageError('PNG has no IEND chunk.')
  return concat(kept)
}

// ---------------------------------------------------------------- WebP ----

// Allowlist of image chunks; EXIF, XMP and unknown chunks are dropped.
const WEBP_KEPT = new Set(['VP8X', 'VP8 ', 'VP8L', 'ALPH', 'ANIM', 'ANMF', 'ICCP'])

function stripWebp(bytes: Uint8Array): Uint8Array {
  if (
    bytes.length < 12 || ascii(bytes, 0, 4) !== 'RIFF' || ascii(bytes, 8, 4) !== 'WEBP'
  ) {
    throw new MalformedImageError('Not a WebP file.')
  }
  const riffSize = bytes[4] | (bytes[5] << 8) | (bytes[6] << 16) | (bytes[7] * 0x1000000)
  const limit = Math.min(bytes.length, 8 + riffSize)
  const kept: Uint8Array[] = []
  let offset = 12
  let sawImage = false
  while (offset + 8 <= limit) {
    const type = ascii(bytes, offset, 4)
    const size =
      bytes[offset + 4] | (bytes[offset + 5] << 8) | (bytes[offset + 6] << 16) |
      (bytes[offset + 7] * 0x1000000)
    const end = offset + 8 + size + (size % 2)
    if (offset + 8 + size > limit) throw new MalformedImageError('Bad WebP chunk length.')
    const chunk = bytes.slice(offset, Math.min(end, limit))
    if (type === 'VP8X' && chunk.length >= 9) {
      chunk[8] &= ~(0x08 | 0x04) // clear EXIF and XMP flags
    }
    if (WEBP_KEPT.has(type)) kept.push(chunk)
    if (type === 'VP8 ' || type === 'VP8L' || type === 'ANMF') sawImage = true
    offset = end
  }
  if (!sawImage) throw new MalformedImageError('WebP has no image data.')
  const body = concat(kept)
  const header = new Uint8Array(12)
  header.set([0x52, 0x49, 0x46, 0x46]) // RIFF
  const size = body.length + 4
  header.set([size & 0xff, (size >> 8) & 0xff, (size >> 16) & 0xff, (size >>> 24) & 0xff], 4)
  header.set([0x57, 0x45, 0x42, 0x50], 8) // WEBP
  return concat([header, body])
}
