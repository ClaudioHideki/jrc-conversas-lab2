const sha256 = value =>
  typeof value === 'string' && /^[0-9a-f]{64}$/.test(value);
const time = value =>
  typeof value === 'number' &&
  Number.isFinite(value) &&
  value >= 0 &&
  value <= 86400;

// This validates an authorized DTO, never authorizes its recording or infers
// times from the text. Playback also binds these times to the exact audio hash.
export const validTranscriptTiming = data => {
  if (!Array.isArray(data.segments)) return false;
  if (
    [
      'not_supplied_by_native_source',
      'not_available_within_source_limit',
    ].includes(data.temporal_alignment)
  )
    return data.segments.length === 0;
  if (
    data.temporal_alignment !== 'native_source_timestamps' ||
    data.timing_schema_version !== 1 ||
    !sha256(data.audio_sha256) ||
    !time(data.duration_seconds) ||
    data.duration_seconds <= 0 ||
    typeof data.text !== 'string' ||
    !data.text.trim() ||
    data.segments.length < 1 ||
    data.segments.length > 4000
  )
    return false;

  const ids = new Set();
  let previousStart = -1;
  let bytes = 0;
  const encoder = new TextEncoder();
  const valid = data.segments.every(segment => {
    if (
      !segment ||
      typeof segment !== 'object' ||
      Array.isArray(segment) ||
      typeof segment.id !== 'string' ||
      !/^[0-9A-Za-z_.:-]{1,255}$/.test(segment.id) ||
      ids.has(segment.id) ||
      !time(segment.start) ||
      !time(segment.end) ||
      segment.start >= segment.end ||
      segment.start < previousStart ||
      segment.end > data.duration_seconds + 0.01 ||
      typeof segment.text !== 'string' ||
      !segment.text.trim() ||
      (segment.speaker !== undefined &&
        segment.speaker !== null &&
        (typeof segment.speaker !== 'string' ||
          segment.speaker.length < 1 ||
          segment.speaker.length > 64))
    )
      return false;
    const length = encoder.encode(segment.text).length;
    if (length > 16000) return false;
    bytes += length;
    ids.add(segment.id);
    previousStart = segment.start;
    return true;
  });
  return valid && bytes <= 500000;
};

export const transcriptTimeLabel = value => {
  const seconds = Math.floor(value);
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  const remainder = seconds % 60;
  const clock = `${String(minutes).padStart(2, '0')}:${String(remainder).padStart(2, '0')}`;
  return hours ? `${String(hours).padStart(2, '0')}:${clock}` : clock;
};
