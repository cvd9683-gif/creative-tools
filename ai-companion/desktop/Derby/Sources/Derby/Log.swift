import os

/// Derby's log lines, readable with `/usr/bin/log show --predicate 'process == "Derby"' --last 5m`.
/// NSLog text shows as <private> there, so these are marked public. Never log chat text: bot names and states only.
private let logger = Logger(subsystem: "app.derby.mac", category: "derby")
func dlog(_ s: String) { logger.notice("[derby] \(s, privacy: .public)") }
