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

function nextWindow(status, now) {
  return intervals(status).find(w => w.end > now) || null
}
