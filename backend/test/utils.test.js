const test = require('node:test');
const assert = require('node:assert/strict');
const { haversineMeters, isValidCoordinate, validLicense, validAvailability, validPhone } = require('../src/utils');

test('haversine distance is zero for the same point', () => {
  assert.equal(haversineMeters(10, 106, 10, 106), 0);
});

test('haversine distance measures nearby points in meters', () => {
  const distance = haversineMeters(10, 106, 10.001, 106);
  assert.ok(distance > 100 && distance < 112);
});

test('coordinate validation rejects out-of-range and non-finite values', () => {
  assert.equal(isValidCoordinate(90, 180), true);
  assert.equal(isValidCoordinate(91, 0), false);
  assert.equal(isValidCoordinate(0, Number.NaN), false);
});
test('Touching intervals are valid, conflicting times are not', () => {
  const first = {dayOfWeek: 1, startTime: '08:00', endTime: '12:00'};
  const second = {dayOfWeek: 1, startTime: '12:00', endTime: '14:00'};
  assert.equal(validAvailability([second,first]), true);
  assert.equal(validAvailability([first,{...first,dayOfWeek: 2}]), true);
  assert.equal(validAvailability([first,first]), false);
  assert.equal(validAvailability([{...first,endTime:'24:30'}]), false);
  assert.equal(validAvailability([]), true);
  assert.equal(validAvailability([null]), false);
});

test('Contact numbers and document links reject malformed input', () => {
  for (const phone of ['', '+84901111111', '0901111111']) assert.ok(validPhone(phone));
  for (const phone of ['000', ['0901111111'], 'a0901111111']) assert.ok(!validPhone(phone));
  assert.ok(validLicense('https://example.test/giay-phep.pdf'));
  for (const value of ['https://', 'https:///file', 'http://example.test', 'https://foo:bar@example.test', null]) {
    assert.ok(!validLicense(value));
  }
});
