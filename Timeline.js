function minutes(time) {
  const parts = time.split(":")
  return Number(parts[0]) * 60 + Number(parts[1])
}

function intervals(status) {
  if (status === "clear" || status === "unknown") return []
  return status.split(", ").map(range => {
    const pair = range.split("–")
    return {start: minutes(pair[0]), end: minutes(pair[1]), range: range}
  }).sort((a,b) => a.start - b.start)
}

function timeLabel(n) {
  if (n === 1440) return "24:00"
  return String(Math.floor(n / 60) % 24).padStart(2, "0") + ":" + String(n % 60).padStart(2, "0")
}

// Use minutes relative to today's midnight. Join touching windows across days.
function nextWindow(days, today, group, now) {
  const windows = []
  for (const day of days) {
    const offset = day.date === today ? 0 : 1440
    const row = day.rows.find(r => r.group === group)
    if (!row || row.status === "unknown") continue
    for (const interval of intervals(row.status)) {
      const start = interval.start + offset
      const end = interval.end + offset
      if (end <= start) continue
      const last = windows[windows.length - 1]
      if (last && start <= last.end) last.end = Math.max(end, last.end)
      else windows.push({start, end, date: day.date})
    }
  }
  const slot = windows.find(w => w.end > now)
  if (!slot) return null
  slot.range = timeLabel(slot.start % 1440) + "–" + timeLabel(slot.end === 2880 ? 1440 : slot.end)
  slot.active = slot.start <= now
  slot.remaining = (slot.active ? slot.end : slot.start) - now
  return slot
}

function reminderKey(slot, group, lead, sent) {
  if (!group || !slot || slot.active || slot.remaining > lead) return ""
  const key = group + "/" + slot.date + "/" + (slot.start % 1440)
  return sent.includes(key) ? "" : key
}
