import { assert, assertEquals, assertThrows } from 'jsr:@std/assert@1'
import { MalformedImageError, stripImageMetadata } from './strip-image-metadata.ts'

const text = (s: string) => new TextEncoder().encode(s)
const has = (haystack: Uint8Array, needle: string) => {
  const n = text(needle)
  outer: for (let i = 0; i + n.length <= haystack.length; i++) {
    for (let j = 0; j < n.length; j++) if (haystack[i + j] !== n[j]) continue outer
    return true
  }
  return false
}
const cat = (...parts: (number[] | Uint8Array)[]) => {
  const arrays = parts.map((p) => (p instanceof Uint8Array ? p : Uint8Array.from(p)))
  const out = new Uint8Array(arrays.reduce((n, a) => n + a.length, 0))
  let o = 0
  for (const a of arrays) { out.set(a, o); o += a.length }
  return out
}
const segment = (marker: number, payload: Uint8Array) =>
  cat([0xff, marker, (payload.length + 2) >> 8, (payload.length + 2) & 0xff], payload)

/** Big-endian TIFF with IFD0 = {Orientation, GPS IFD pointer}, GPS IFD = {lat ref}. */
function exifWithGps(orientation: number) {
  const tiff = cat(
    [0x4d, 0x4d, 0x00, 0x2a, 0x00, 0x00, 0x00, 0x08],
    [0x00, 0x02],
    [0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, orientation, 0x00, 0x00],
    [0x88, 0x25, 0x00, 0x04, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x26],
    [0x00, 0x00, 0x00, 0x00],
    // GPS IFD at 0x26: one entry GPSLatitudeRef = "N"
    [0x00, 0x01, 0x00, 0x01, 0x00, 0x02, 0x00, 0x00, 0x00, 0x02, 0x4e, 0x00, 0x00, 0x00],
    [0x00, 0x00, 0x00, 0x00],
    text('GPSSecretLocation3.1390N101.6869E'),
  )
  return segment(0xe1, cat(text('Exif\0\0'), tiff))
}

const SCAN = cat([0xff, 0xda, 0x00, 0x08, 0x01, 0x01, 0x00, 0x00, 0x3f, 0x00], [1, 2, 3, 0xff, 0x00, 4, 5], [0xff, 0xd9])
const DQT = segment(0xdb, Uint8Array.from([0x00, ...new Array(64).fill(1)]))
const jfif = segment(0xe0, cat(text('JFIF\0'), [1, 1, 0, 0, 1, 0, 1, 0, 0]))

Deno.test('JPEG loses GPS, XMP, comments; keeps orientation and image data', () => {
  const input = cat(
    [0xff, 0xd8],
    jfif,
    exifWithGps(6),
    segment(0xe1, text('http://ns.adobe.com/xap/1.0/\0<x:xmpmeta>Lokasi rumah</x:xmpmeta>')),
    segment(0xed, text('Photoshop 3.0\0IPTC city')),
    segment(0xfe, text('taken at home')),
    DQT,
    SCAN,
  )
  const out = stripImageMetadata(input, 'jpg')
  for (const leaked of ['GPSSecretLocation', 'xmpmeta', 'Lokasi', 'IPTC', 'taken at home']) {
    assert(!has(out, leaked), `${leaked} must be removed`)
  }
  assert(has(out, 'JFIF'))
  assert(has(out, 'Exif'), 'orientation is kept in a minimal EXIF block')
  // Minimal EXIF: orientation 6, no GPS pointer.
  const exifAt = out.findIndex((b, i) => b === 0xff && out[i + 1] === 0xe1)
  assertEquals(out[exifAt + 2 + 2 + 6 + 8 + 2 + 8 + 1], 6)
  assertEquals(out.subarray(out.length - SCAN.length), SCAN, 'scan data unchanged')
})

Deno.test('JPEG with upright orientation gets no EXIF block at all', () => {
  const out = stripImageMetadata(cat([0xff, 0xd8], jfif, exifWithGps(1), DQT, SCAN), 'jpg')
  assert(!has(out, 'Exif'))
  assert(!has(out, 'GPSSecret'))
})

Deno.test('ICC colour profile survives', () => {
  const icc = segment(0xe2, cat(text('ICC_PROFILE\0'), [1, 1, 9, 9, 9]))
  const out = stripImageMetadata(cat([0xff, 0xd8], jfif, icc, DQT, SCAN), 'jpg')
  assert(has(out, 'ICC_PROFILE'))
})

Deno.test('malformed JPEG is rejected', () => {
  assertThrows(() => stripImageMetadata(Uint8Array.from([0xff, 0xd8, 0x00, 0x11]), 'jpg'), MalformedImageError)
  assertThrows(() => stripImageMetadata(cat([0xff, 0xd8], [0xff, 0xdb, 0xff, 0xff]), 'jpg'), MalformedImageError)
  assertThrows(() => stripImageMetadata(cat([0xff, 0xd8], jfif, [0xff, 0xd9]), 'jpg'), MalformedImageError)
})

function pngChunk(type: string, data: Uint8Array) {
  const len = data.length
  return cat([len >>> 24, (len >> 16) & 255, (len >> 8) & 255, len & 255], text(type), data, [0, 0, 0, 0])
}

Deno.test('PNG text, EXIF and time chunks are removed', () => {
  const input = cat(
    [137, 80, 78, 71, 13, 10, 26, 10],
    pngChunk('IHDR', new Uint8Array(13)),
    pngChunk('tEXt', text('Location\0Taman Melati')),
    pngChunk('eXIf', text('MM GPSdata')),
    pngChunk('tIME', new Uint8Array(7)),
    pngChunk('IDAT', Uint8Array.from([1, 2, 3])),
    pngChunk('IEND', new Uint8Array(0)),
  )
  const out = stripImageMetadata(input, 'png')
  assert(!has(out, 'Taman Melati') && !has(out, 'GPSdata') && !has(out, 'tIME'))
  assert(has(out, 'IHDR') && has(out, 'IDAT') && has(out, 'IEND'))
})

function webpChunk(type: string, data: Uint8Array) {
  const n = data.length
  return cat(text(type), [n & 255, (n >> 8) & 255, (n >> 16) & 255, n >>> 24], data, n % 2 ? [0] : [])
}

Deno.test('WebP EXIF/XMP chunks are removed and VP8X flags cleared', () => {
  const vp8x = Uint8Array.from([0x0c, 0, 0, 0, 1, 0, 0, 1, 0, 0])
  const body = cat(
    text('WEBP'),
    webpChunk('VP8X', vp8x),
    webpChunk('VP8 ', Uint8Array.from([9, 9, 9])),
    webpChunk('EXIF', text('GPSLatitude 3.1N')),
    webpChunk('XMP ', text('<xmp>home</xmp>')),
  )
  const input = cat(text('RIFF'), [body.length & 255, (body.length >> 8) & 255, 0, 0], body)
  const out = stripImageMetadata(input, 'webp')
  assert(!has(out, 'GPSLatitude') && !has(out, '<xmp>'))
  assertEquals(out[12 + 8] & 0x0c, 0, 'EXIF/XMP flags cleared')
  const riff = out[4] | (out[5] << 8) | (out[6] << 16) | (out[7] << 24)
  assertEquals(riff, out.length - 8)
})

Deno.test('real JPEG keeps byte-identical image data after the scan', async () => {
  const jpg = await Deno.readFile(
    new URL('../../../content/semester1/pengesahan-supabase.jpg', import.meta.url),
  )
  const out = stripImageMetadata(jpg, 'jpg')
  const scanAt = (b: Uint8Array) => b.findIndex((v, i) => v === 0xff && b[i + 1] === 0xda)
  assertEquals(out.subarray(scanAt(out)), jpg.subarray(scanAt(jpg)))
  assertEquals(stripImageMetadata(out, 'jpg'), out, 'stripping is idempotent')
})

Deno.test('real PNG drops provenance/text chunks but keeps pixels', async () => {
  const png = await Deno.readFile(new URL('../../../assets/icons/app_icon.png', import.meta.url))
  const out = stripImageMetadata(png, 'png')
  assert(!has(out, 'openai') && !has(out, 'OpenAI'), 'embedded tool metadata removed')
  assert(has(out, 'IDAT') && has(out, 'IEND'))
})
