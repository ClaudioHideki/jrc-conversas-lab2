export const observedSlaAverages = [
  'first_response_average_seconds',
  'attendance_average_seconds',
  'resolution_average_seconds',
];

export const secondsToMinutes = seconds =>
  seconds === null ? null : Number((seconds / 60).toFixed(2));
