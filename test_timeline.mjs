import assert from "node:assert/strict"
import {readFileSync} from "node:fs"
import {runInNewContext} from "node:vm"
import test from "node:test"

const api = {}
runInNewContext(readFileSync(new URL("./Timeline.js", import.meta.url), "utf8"), api)
const today = "2026-12-21"
const tomorrow = "2026-12-22"
const day = (date, status) => ({date, rows: [{group: "2.1", status}]})
const next = (days, minute) => api.nextWindow(days, today, "2.1", minute)

test("clear, unknown and missing selections have no countdown", () => {
  for (const status of ["clear", "unknown"]) assert.equal(next([day(today, status)], 300), null)
  assert.equal(api.nextWindow([day(today, "10:00–11:00")], today, "", 300), null)
})

test("start is inclusive and end exclusive", () => {
  const days = [day(today, "10:00–11:30, 13:00–14:00")]
  assert.equal(next(days, 599).remaining, 1)
  assert.equal(next(days, 600).active, true)
  assert.equal(next(days, 600).remaining, 90)
  assert.equal(next(days, 690).remaining, 90)
  assert.equal(next(days, 840), null)
})

test("tomorrow follows today and contiguous outages merge", () => {
  const days = [day(today, "22:00–24:00"), day(tomorrow, "00:00–01:30")]
  const slot = next(days, 1430)
  assert.equal(slot.remaining, 100)
  assert.equal(slot.range, "22:00–01:30")
  assert.equal(next([day(tomorrow, "00:10–02:00")], 1430).remaining, 20)
})

test("one reminder per group and start even across midnight", () => {
  const days = [day(tomorrow, "00:10–02:00")]
  const key = (now, sent) => api.reminderKey(next(days, now), "2.1", 15, sent)
  assert.equal(key(1434, []), "")
  const sent = key(1435, [])
  assert.ok(sent)
  assert.equal(key(1436, [sent]), "")
  const afterMidnight = api.nextWindow(days, tomorrow, "2.1", 0)
  assert.equal(api.reminderKey(afterMidnight, "2.1", 15, [sent]), "")
  assert.equal(api.reminderKey(next(days, 1450), "2.1", 15, []), "")
})
