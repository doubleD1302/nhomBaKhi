const test = require('node:test');
const assert = require('node:assert/strict');
const { checkTime } = require('../src/attendance');
const at = t => new Date('2026-12-31T' + t + ':00+07:00');
const shift = { starts: at('08:00'), ends: at('12:00'), vi_do: 10, kinh_do: 106, check_in_luc: at('07:45') };
test('Early in and late out cannot inflate payable time, even across a month boundary', () => {
  const out = checkTime(shift, new Date('2027-01-01T00:30:00+07:00'), false, 10, 106);
  assert.equal(out.hours, 4);
  assert.equal(out.status, 'CAN_DUYET_THU_CONG');
  assert.match(out.warning, /muộn/);
});
test('Distance is checked at both ends and a previous warning persists', () => {
  assert.equal(checkTime(shift, at('07:45'), true, 10, 106).status, 'CHO_DUYET');
  assert.equal(checkTime(shift, at('12:00'), false, 11, 106).status, 'CAN_DUYET_THU_CONG');
  assert.equal(checkTime({...shift, canh_bao:'xa'}, at('11:00'), false, 10, 106).status,'CAN_DUYET_THU_CONG');
  assert.ok(checkTime(shift, at('07:58'), false, 10, 106).error);
});
