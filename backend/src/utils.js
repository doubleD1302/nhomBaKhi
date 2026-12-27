function asyncHandler(handler) {
  return (req, res, next) => Promise.resolve(handler(req, res, next)).catch(next);
}

function haversineMeters(lat1, lon1, lat2, lon2) {
  const radians = (degrees) => (degrees * Math.PI) / 180;
  const dLat = radians(lat2 - lat1);
  const dLon = radians(lon2 - lon1);
  const a = Math.sin(dLat / 2) ** 2
    + Math.cos(radians(lat1)) * Math.cos(radians(lat2)) * Math.sin(dLon / 2) ** 2;
  return 6371000 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function isValidCoordinate(latitude, longitude) {
  return Number.isFinite(latitude) && latitude >= -90 && latitude <= 90
    && Number.isFinite(longitude) && longitude >= -180 && longitude <= 180;
}

function validPhone(value = '') {
  return typeof value === 'string' && (!value.trim() || /^\+?[0-9]{9,15}$/.test(value.trim()));
}

function validLicense(value) {
  if (typeof value !== 'string' || !/^https:\/\/[^\s/\\]+/i.test(value.trim()) || /[\s\\]/.test(value.trim())) return false;
  try {
    const url = new URL(value.trim());
    return url.protocol === 'https:' && !!url.hostname && !url.username && !url.password;
  } catch { return false; }
}

function validAvailability(slots) {
  const time = (t) => typeof t === 'string' && /^(?:[01]\d|2[0-3]):[0-5]\d$/.test(t);
  if (!Array.isArray(slots) || slots.length > 70) return false;
  return slots.every((entry, index) => entry && Number.isInteger(entry.dayOfWeek)
    && entry.dayOfWeek >= 1 && entry.dayOfWeek <= 7
    && time(entry.startTime) && time(entry.endTime) && entry.startTime < entry.endTime
    && !slots.slice(0, index).some(prev => prev.dayOfWeek === entry.dayOfWeek
      && prev.startTime < entry.endTime && prev.endTime > entry.startTime));
}

module.exports = { asyncHandler, haversineMeters, isValidCoordinate, validPhone, validLicense, validAvailability };