# Interview notes (fictional) — 2026-12-02, Change Manager (CM) and Systems Engineer (SE)

- CM: "Every normal and emergency change is approved by CAB or by me before implementation. No exceptions."
  → *Assertion* (a claim by management about a control). Must be tested, not accepted.
- CM: "Requesters cannot approve their own changes; the tool blocks it."
  → Assertion. Test: look for approved_by = requested_by in the export; ask for the tool configuration.
- SE: "When the firewall needed an urgent rule at night I asked the on-call manager on the phone and logged
  the approval the next morning."
  → Possible emergency process gap: approval date after implementation.
- SE: "Standard changes are things like restarting a service or adding disk space; we always test them."
  → Assertion; check the `tested` attribute for standard changes.
- CM: "We have no tool that detects unticketed changes."
  → Design gap; out of the sample test, report as observation.
